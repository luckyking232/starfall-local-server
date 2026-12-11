"""Loopback transport composition used unchanged on PC and Android."""
import socket
import threading
import uuid
from contextlib import suppress
from pathlib import Path

from .application import Application
from .models import RequestContext
from .protocol import (
    FrameDecodeError,
    FrameDecoder,
    UnsupportedCommand,
    command_for_name,
    decode_envelope,
    encode_envelope,
    encode_frame,
)


class LocalServer:
    def __init__(self, data_dir, slot_id="demo", port=0):
        if type(port) is not int or not 0 <= port <= 65535:
            raise ValueError("port must be in 0..65535")
        self.data_dir = Path(data_dir)
        self.slot_id = slot_id
        self._requested_port = port
        self._port = 0
        self._lifecycle_lock = threading.Lock()
        self._lock = threading.RLock()
        self._stopping = threading.Event()
        self._listener = None
        self._accept_thread = None
        self._clients = set()
        self._workers = set()
        self._application = None

    @property
    def port(self):
        return self._port

    @property
    def running(self):
        with self._lock:
            return bool(self._listener and self._listener.fileno() >= 0 and self._accept_thread
                        and self._accept_thread.is_alive() and not self._stopping.is_set())

    def start(self):
        with self._lifecycle_lock:
            if self.running:
                return
            self._stop()
            self._start()

    def _start(self):
        with self._lock:
            # An accept or worker which outlives its join keeps its own stop signal.
            stopping = threading.Event()
            application = Application(self.data_dir)
            listener = None
            try:
                listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
                listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                listener.bind(("127.0.0.1", self._requested_port))
                listener.listen(16)
                listener.settimeout(0.2)
                port = listener.getsockname()[1]
                accept_thread = threading.Thread(
                    target=self._accept, args=(listener, application, stopping),
                    daemon=True, name="starfall-listener",
                )
                accept_thread.start()
            except BaseException:
                stopping.set()
                if listener is not None:
                    with suppress(OSError):
                        listener.close()
                with suppress(Exception):
                    application.close()
                raise
            self._stopping = stopping
            self._port = port
            self._application = application
            self._listener = listener
            self._accept_thread = accept_thread

    def stop(self):
        with self._lifecycle_lock:
            self._stop()

    def _stop(self):
        application = None
        try:
            with self._lock:
                self._stopping.set()
                listener, self._listener = self._listener, None
                accept_thread, self._accept_thread = self._accept_thread, None
                clients, workers = list(self._clients), list(self._workers)
                application, self._application = self._application, None
                if listener:
                    with suppress(OSError):
                        listener.close()
                for client in clients:
                    with suppress(OSError):
                        client.shutdown(socket.SHUT_RDWR)
                    with suppress(OSError):
                        client.close()
            current = threading.current_thread()
            if accept_thread is not None and accept_thread is not current and accept_thread.is_alive():
                accept_thread.join(timeout=2)
            for worker in workers:
                if worker is not current and worker.is_alive():
                    worker.join(timeout=6)
        finally:
            if application is not None:
                application.close()

    def _accept(self, listener, application, stopping):
        while not stopping.is_set():
            try:
                client, _ = listener.accept()
            except socket.timeout:
                continue
            except OSError:
                return
            client.settimeout(0.5)
            with self._lock:
                if stopping.is_set():
                    client.close()
                    return
                if len(self._clients) >= 16:
                    client.close()
                    continue
                try:
                    worker = threading.Thread(
                        target=self._handle, args=(client, application, stopping),
                        daemon=True, name="starfall-session",
                    )
                    worker.start()
                except Exception:
                    client.close()
                    continue
                self._clients.add(client)
                self._workers.add(worker)

    def _dispatch(self, client, application, frame, session_id):
        if frame.command >= 100000:
            raise ValueError("client sent a response frame")
        try:
            request = decode_envelope(frame.command, frame.payload)
        except UnsupportedCommand as error:
            command = frame.command + 100000
            payload = encode_envelope(command, error.sequence, {}, ret_code=-1000)
            client.sendall(encode_frame(command, payload))
            return
        context = RequestContext(self.slot_id, session_id, request.sequence)
        outcome = application.dispatch(frame.command, request.body, context)
        # Encode every packet before delivering any part of a committed outcome.
        packets = []
        for notice in outcome.notifications:
            command = command_for_name(notice.name)
            packets.append(encode_frame(command, encode_envelope(command, 0, notice.body)))
        response_command = frame.command + 100000
        packets.append(encode_frame(response_command, encode_envelope(response_command, request.sequence, outcome.body, outcome.ret_code)))
        client.sendall(b"".join(packets))

    def _handle(self, client, application, stopping):
        session_id = uuid.uuid4().hex
        decoder = FrameDecoder()
        try:
            while not stopping.is_set():
                try:
                    chunk = client.recv(65536)
                except socket.timeout:
                    continue
                if not chunk:
                    decoder.finish()
                    return
                fatal = False
                try:
                    frames = decoder.feed(chunk)
                except FrameDecodeError as error:
                    frames = error.completed_frames
                    fatal = True
                for frame in frames:
                    self._dispatch(client, application, frame, session_id)
                if fatal:
                    return
        except (OSError, ValueError):
            # Invalid streams and disconnected peers affect this connection only.
            return
        finally:
            client.close()
            with self._lock:
                self._clients.discard(client)
                self._workers.discard(threading.current_thread())
