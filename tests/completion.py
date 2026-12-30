"""Exercise the CLI against controlled Spark Connect stream endings."""
import subprocess
import sys
import uuid
from concurrent.futures import ThreadPoolExecutor

import grpc
import pyarrow as pa
from pyspark.sql.connect.proto import base_pb2 as pb, base_pb2_grpc as rpc


def batch(size):
    table = pa.table({"id": pa.array(range(size), type=pa.int64())})
    sink = pa.BufferOutputStream()
    with pa.ipc.new_stream(sink, table.schema) as writer:
        writer.write_table(table)
    return sink.getvalue().to_pybytes()


class Peer(rpc.SparkConnectServiceServicer):
    def __init__(self, mode):
        self.mode = mode
        self.events = []

    def ExecutePlan(self, request, context):
        self.events.append(request)
        if self.mode == "declined":
            context.abort(grpc.StatusCode.UNIMPLEMENTED, "reattachment disabled")
        size = {"empty": 0, "limit": 101}.get(self.mode, 1)
        data = b"bad IPC" if self.mode == "decode" else batch(size)
        ids = dict(session_id=request.session_id, operation_id=request.operation_id)
        chunk = pb.ExecutePlanResponse.ArrowBatch(row_count=size, data=data)
        yield pb.ExecutePlanResponse(**ids, response_id="1", arrow_batch=chunk)
        if self.mode == "prefix":
            return
        if self.mode == "early":
            context.abort(grpc.StatusCode.UNAVAILABLE, "lost stream")
        yield pb.ExecutePlanResponse(**ids, response_id="2",
                                     result_complete=pb.ExecutePlanResponse.ResultComplete())
        if self.mode == "extra":
            yield pb.ExecutePlanResponse(**ids, response_id="3", arrow_batch=chunk)
        if self.mode == "late":
            context.abort(grpc.StatusCode.UNAVAILABLE, "lost final status")

    def ReleaseExecute(self, request, context):
        self.events.append(request)
        if self.mode in ("release", "decode"):
            context.abort(grpc.StatusCode.INTERNAL, "release refused")
        return pb.ReleaseExecuteResponse(session_id=request.session_id,
                                         operation_id=request.operation_id)

    def ReleaseSession(self, request, context):
        self.events.append(request)
        return pb.ReleaseSessionResponse(session_id=request.session_id)


def check(mode, error=None):
    peer = Peer(mode)
    with ThreadPoolExecutor(max_workers=2) as pool:
        server = grpc.server(pool)
        rpc.add_SparkConnectServiceServicer_to_server(peer, server)
        port = server.add_insecure_port("127.0.0.1:0")
        server.start()
        try:
            command = "dependent" if mode == "twice" else "sql"
            result = subprocess.run([sys.argv[1], "--port", str(port), command, "SELECT 0L"],
                                    capture_output=True, close_fds=False, timeout=30)
        finally:
            server.stop(0).wait()
    if error:
        assert result.returncode == 1 and not result.stdout and error in result.stderr, (mode, result)
    else:
        assert result.returncode == 0 and result.stdout == (b"" if mode == "empty" else b"0\n"), (mode, result)
    session = peer.events.pop()
    assert isinstance(session, pb.ReleaseSessionRequest)
    assert len(peer.events) == (4 if mode == "twice" else 2), mode
    seen = set()
    for start, release in zip(peer.events[::2], peer.events[1::2]):
        assert any(o.reattach_options.reattachable for o in start.request_options)
        assert str(uuid.UUID(start.operation_id)) == start.operation_id
        assert start.operation_id not in seen
        seen.add(start.operation_id)
        assert release.HasField("release_all")
        assert release.operation_id == start.operation_id
        assert release.session_id == start.session_id == session.session_id
        assert release.user_context == start.user_context
    print("Spark operation check passed", mode)


check("prefix", b"missing ResultComplete")
check("early", b"lost stream")
check("extra", b"unexpected response")
check("late", b"lost final status")
check("declined", b"reattachment disabled")
check("limit", b"more than 100 rows")
check("decode", b"invalid or oversized Arrow batch")
check("release", b"release refused")
check("empty")
check("twice")
