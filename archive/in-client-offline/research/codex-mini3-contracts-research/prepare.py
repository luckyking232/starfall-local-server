from pathlib import Path
import shutil
import subprocess


work = Path(__file__).resolve().parent
project = work.parents[1]
frozen = project / 'outputs/game-code-134405'
tool = project.parent / 'server-exports/monster-defense-research-20261125/tools/unluac-java8.jar'
opmap = project.parent / 'XL/xl_updata_tool/tools/lua/opmap'
java = shutil.which('java')
modules = (
    'Util', 'BaseActivityGameDifficulty', 'BaseActivityStageGame', 'BaseActivityStageConfig', 'BaseTask',
    'Activity3MiniGameWindow', 'Activity3MiniGameSubmitWindow', 'Activity3_MiniGameService',
)


def unluac(*args):
    return subprocess.run([java, '-jar', str(tool), *map(str, args)], check=True, capture_output=True).stdout


def assembly_rows(program):
    return [row for row in program.splitlines() if row.strip() and not row.startswith((b'.op\t', b'.op '))]


for module in modules:
    file = frozen / f'{module}.lua'
    frozen_assembly = unluac('--disassemble', '--opmap', opmap, file)
    instructions = assembly_rows(frozen_assembly)
    assembly = work / f'{module}.asm'
    assembly.write_bytes(b'\n'.join(instructions) + b'\n')
    bytecode = work / file.name
    unluac('--assemble', '--output', bytecode, assembly)
    roundtrip = unluac('--disassemble', bytecode)
    assert instructions == assembly_rows(roundtrip), module
    print(f'{module}: frozen instruction roundtrip OK')
