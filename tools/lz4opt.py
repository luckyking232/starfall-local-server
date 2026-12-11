"""LZ4 raw block 最优解析压缩与精确凑长工具。

- compress_block(data)：输出合法 LZ4 raw block（非 store_size 帧），
  使用 hash 链匹配 + 按位置动态规划的最优解析，压缩率优于 LZ4HC12。
- fit_to_size(data, target_size)：在不超过 target_size 的最优解析基础上，
  通过“缩短 match、把字节归还后续 literal run”的合法编码操作精确凑到
  target_size 字节；解码结果与 data 完全一致。

遵守 LZ4 block 末尾约束：最后一个 sequence 仅含 literal，
最后一个 match 起点距块尾至少 12 字节，末尾 5 字节恒为 literal。
"""

from __future__ import annotations

from collections import deque

MIN_MATCH = 4
MAX_OFFSET = 65535
MFLIMIT = 12
LAST_LITERALS = 5

_HASH_BITS = 17
_HASH_SIZE = 1 << _HASH_BITS
_HASH_MULT = 2654435761
_MAX_CHAIN = 4096
# 低长度档内全部枚举，更高档只取档顶（代价相同，长度最大占优）
_FULL_ENUM_LIMIT = 273


def _lit_extra(length: int) -> int:
    return 0 if length < 15 else 1 + (length - 15) // 255


def _match_extra(length: int) -> int:
    return 0 if length < 19 else 1 + (length - 19) // 255


def _sequence_size(lit_len: int, match_len: int | None) -> int:
    if match_len is None:
        return 1 + _lit_extra(lit_len) + lit_len
    return 1 + _lit_extra(lit_len) + lit_len + 2 + _match_extra(match_len)


def _parse_size(parse: list[list[int]]) -> int:
    # parse: [lit_start, lit_len, offset, match_len]，offset<0 表示末尾 literal 段
    total = 0
    for _lit_start, lit_len, offset, match_len in parse:
        total += _sequence_size(lit_len, None if offset < 0 else match_len)
    return total


def _match_length(data: bytes, earlier: int, current: int, n: int) -> int:
    length = 0
    while current + length + 16 <= n and (
        data[earlier + length : earlier + length + 16]
        == data[current + length : current + length + 16]
    ):
        length += 16
    while current + length < n and data[earlier + length] == data[current + length]:
        length += 1
    return length


def _find_matches(data: bytes) -> tuple[list[int], list[int]]:
    """每个位置的最长 match 长度与对应 offset（offset 代价恒定，最长即最优）。"""
    n = len(data)
    best_len = [0] * n
    best_off = [0] * n
    last_start = n - MFLIMIT
    if last_start < 1:
        return best_len, best_off
    head = [-1] * _HASH_SIZE
    prev = [-1] * n
    for i in range(last_start + 1):
        value = int.from_bytes(data[i : i + 4], "little")
        slot = ((value * _HASH_MULT) & 0xFFFFFFFF) >> (32 - _HASH_BITS)
        candidate = head[slot]
        best = 0
        best_offset = 0
        walked = 0
        while candidate >= 0 and walked < _MAX_CHAIN:
            offset = i - candidate
            if offset > MAX_OFFSET:
                break
            walked += 1
            # 快速过滤：只有能超过当前最优才做完整比较
            probe = candidate + best
            if data[probe] == data[i + best]:
                length = _match_length(data, candidate, i, n)
                if length > best:
                    best = length
                    best_offset = offset
                    if i + best >= n:
                        break
            candidate = prev[candidate]
        if best >= MIN_MATCH:
            best_len[i] = best
            best_off[i] = best_offset
        prev[i] = head[slot]
        head[slot] = i
    return best_len, best_off


def _optimal_parse(data: bytes) -> list[list[int]]:
    """序列边界 DP，literal 长度附加字节精确建模。

    dp[j] = 编码前缀 [0:j) 且 j 为序列边界（match 恰好结束于 j）的最小字节数。
    从边界 j 出发：literal 段 [j:m) + 一个 match (m, l)。
      best_in[m] = min over j<=m of dp[j] + lit_cost(m - j)
      dp[m + l] <= best_in[m] + 1(token) + 2(offset) + match_extra(l)
    lit_cost(R) = R + lit_extra(R)。lit_extra 只在 R>=15 时为 1+(R-15)//255，
    用两个滑动窗口最小值（R<=14、15<=R<=269）加一个前缀最小值（R>=270，
    对 R>=525 低估，实际数据不会出现）精确/近似维护，均 O(1) 摊销。
    """
    n = len(data)
    if n == 0:
        return [[0, 0, -1, 0]]
    best_len, best_off = _find_matches(data)
    inf = 1 << 60
    dp = [inf] * (n + 1)
    dp[0] = 0
    match_from = [-1] * (n + 1)  # 边界 i 由哪个 match 起点 m 到达
    bin_parent = [-1] * (n + 1)  # match 起点 m 的最优 literal 段起点 j
    dq_short = deque()  # (dp[j]-j, j)，窗口 j ∈ [m-14, m]
    dq_long = deque()  # (dp[j]-j, j)，窗口 j ∈ [m-269, m-15]
    pref_val = inf  # min(dp[j]-j)，j <= m-270
    pref_idx = -1
    last_start = n - MFLIMIT
    match_end_limit = n - LAST_LITERALS
    for m in range(n + 1):
        value = dp[m] - m
        while dq_short and dq_short[-1][0] >= value:
            dq_short.pop()
        dq_short.append([value, m])
        cut = m - 14
        while dq_short[0][1] < cut:
            dq_short.popleft()
        j = m - 15
        if j >= 0:
            value = dp[j] - j
            while dq_long and dq_long[-1][0] >= value:
                dq_long.pop()
            dq_long.append([value, j])
        cut = m - 269
        while dq_long and dq_long[0][1] < cut:
            dq_long.popleft()
        j = m - 270
        if j >= 0 and dp[j] - j < pref_val:
            pref_val = dp[j] - j
            pref_idx = j
        best_in = dq_short[0][0] + m
        parent = dq_short[0][1]
        if dq_long and dq_long[0][0] + 1 < best_in - m:
            best_in = dq_long[0][0] + m + 1
            parent = dq_long[0][1]
        if pref_idx >= 0 and pref_val + 2 < best_in - m:
            best_in = pref_val + m + 2
            parent = pref_idx
        bin_parent[m] = parent
        if m > last_start or best_in >= inf:
            continue
        limit = best_len[m]
        limit = min(limit, match_end_limit - m)
        if limit < MIN_MATCH:
            continue
        match_base = best_in + 3
        full_hi = min(_FULL_ENUM_LIMIT, limit)
        for length in range(MIN_MATCH, full_hi + 1):
            target = m + length
            cost = match_base + _match_extra(length)
            if cost < dp[target]:
                dp[target] = cost
                match_from[target] = m
        if limit > _FULL_ENUM_LIMIT:
            # 更高代价档只枚举档顶（同档代价相同，档顶覆盖最长）
            length = _FULL_ENUM_LIMIT + 255
            while length < limit:
                target = m + length
                cost = match_base + _match_extra(length)
                if cost < dp[target]:
                    dp[target] = cost
                    match_from[target] = m
                length += 255
            target = m + limit
            cost = match_base + _match_extra(limit)
            if cost < dp[target]:
                dp[target] = cost
                match_from[target] = m
    # 末尾 literal 段：min over j of dp[j] + lit_cost(n - j) + 1(最终 token)
    best_end = 0
    best_total = n + _lit_extra(n)
    for j in range(1, n + 1):
        run = n - j
        total = dp[j] + run + _lit_extra(run)
        if total < best_total:
            best_total = total
            best_end = j
    # 回溯：best_end 是最后一个序列边界，向前依次还原 match 与 literal 段
    parse: list[list[int]] = [[best_end, n - best_end, -1, 0]]
    cursor = best_end
    while cursor > 0:
        start = match_from[cursor]
        parent = bin_parent[start]
        parse.append([parent, start - parent, best_off[start], cursor - start])
        cursor = parent
    parse.reverse()
    return parse


def _emit(data: bytes, parse: list[list[int]]) -> bytes:
    out = bytearray()
    for lit_start, lit_len, offset, match_len in parse:
        token_lit = min(15, lit_len)
        if offset < 0:
            out.append(token_lit << 4)
            if lit_len >= 15:
                rest = lit_len - 15
                while rest >= 255:
                    out.append(255)
                    rest -= 255
                out.append(rest)
            out += data[lit_start : lit_start + lit_len]
            continue
        match_code = match_len - MIN_MATCH
        token_match = min(15, match_code)
        out.append((token_lit << 4) | token_match)
        if lit_len >= 15:
            rest = lit_len - 15
            while rest >= 255:
                out.append(255)
                rest -= 255
            out.append(rest)
        out += data[lit_start : lit_start + lit_len]
        out += offset.to_bytes(2, "little")
        if match_code >= 15:
            rest = match_code - 15
            while rest >= 255:
                out.append(255)
                rest -= 255
            out.append(rest)
    return bytes(out)


def compress_block(data: bytes) -> bytes:
    """压缩为合法 LZ4 raw block，解码须用 uncompressed_size=len(data)。"""
    data = bytes(data)
    return _emit(data, _optimal_parse(data))


def _inflate_parse(data: bytes, parse: list[list[int]], delta_needed: int) -> None:
    """通过缩短 match（字节归还后续 literal run）把编码增大 delta_needed 字节。

    只产生规范编码；match 长度保持 >= MIN_MATCH，末尾约束不受影响
    （match 起点不变、终点提前）。
    """

    def shortening_delta(index: int, k: int) -> int:
        _ls, _ll, _off, match_len = parse[index]
        next_lit = parse[index + 1][1]
        return (
            k
            + _lit_extra(next_lit + k)
            - _lit_extra(next_lit)
            - (_match_extra(match_len) - _match_extra(match_len - k))
        )

    def apply(index: int, k: int) -> None:
        parse[index][3] -= k
        parse[index + 1][0] -= k
        parse[index + 1][1] += k

    remaining = delta_needed
    match_indices = [i for i in range(len(parse) - 1) if parse[i][2] >= 0]
    # 容量预检：缩短 match 是独立的（只影响自身与紧随的 literal run），
    # 总可凑长量等于各 match 全部缩短到 MIN_MATCH 的 delta 之和。
    capacity = sum(
        shortening_delta(index, parse[index][3] - MIN_MATCH)
        for index in match_indices
        if parse[index][3] > MIN_MATCH
    )
    if delta_needed > capacity:
        raise ValueError(
            f"目标超出可凑长上限：需要 +{delta_needed} 字节，最多 +{capacity} 字节"
        )
    # 第一阶段：大步消耗。k<=200 时 delta <= k+2 <= 202，
    # 而此处 remaining > 300，绝不透支。
    for index in match_indices:
        if remaining <= 300:
            break
        max_k = parse[index][3] - MIN_MATCH
        if max_k <= 0:
            continue
        k = min(max_k, 200)
        delta = shortening_delta(index, k)
        apply(index, k)
        remaining -= delta
    # 第二阶段：精确命中。k<=303 时 delta(k) 与 k 的偏差不超过 ±2，
    # 在不同 match 上尝试 k ∈ [remaining-3, remaining+3] 覆盖档位跳跃。
    while remaining > 0:
        done = False
        for index in match_indices:
            max_k = parse[index][3] - MIN_MATCH
            if max_k <= 0:
                continue
            lo = max(1, remaining - 3)
            hi = min(max_k, remaining + 3)
            for k in range(lo, hi + 1):
                if shortening_delta(index, k) == remaining:
                    apply(index, k)
                    remaining = 0
                    done = True
                    break
            if done:
                break
        if done:
            continue
        # 退化情形：取一个 delta 尽量接近但不超过 remaining 的缩短
        best_choice = None
        for index in match_indices:
            max_k = parse[index][3] - MIN_MATCH
            for k in range(1, min(max_k, remaining + 3) + 1):
                delta = shortening_delta(index, k)
                if (
                    1 <= delta <= remaining
                    and (best_choice is None or delta > best_choice[2])
                ):
                    best_choice = (index, k, delta)
        if best_choice is None:
            raise ValueError(
                f"无法精确凑长：剩余 {remaining} 字节无可用的合法缩短操作"
            )
        apply(best_choice[0], best_choice[1])
        remaining -= best_choice[2]


def fit_to_size(data: bytes, target_size: int) -> bytes:
    """返回长度恰好 target_size 的合法 LZ4 raw block，解码结果与 data 一致。"""
    data = bytes(data)
    if target_size <= 0:
        raise ValueError(f"目标尺寸必须为正：{target_size}")
    parse = _optimal_parse(data)
    base_size = _parse_size(parse)
    if target_size < base_size:
        raise ValueError(
            f"目标尺寸 {target_size} 小于最优压缩尺寸 {base_size}，无法凑长"
        )
    if target_size > base_size:
        _inflate_parse(data, parse, target_size - base_size)
    packed = _emit(data, parse)
    if len(packed) != target_size:
        raise ValueError(
            f"凑长失败：得到 {len(packed)} 字节，目标 {target_size} 字节"
        )
    return packed
