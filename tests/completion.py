"""Exercise the CLI against controlled Spark Connect stream endings."""
import subprocess
import sys
import uuid
from concurrent.futures import ThreadPoolExecutor

import grpc
import pyarrow as pa
from pyspark.sql.connect.plan import Join, SQL
from pyspark.sql.connect.proto import base_pb2 as pb, base_pb2_grpc as rpc


def batch(size):
    table = pa.table({"id": pa.array(range(size), type=pa.int64())})
    return encode(table)


def encode(table):
    sink = pa.BufferOutputStream()
    with pa.ipc.new_stream(sink, table.schema) as writer:
        writer.write_table(table)
    return sink.getvalue().to_pybytes()


LEFT = "SELECT 1L AS id, 10L AS lhs"
RIGHT = "SELECT 1L AS id, 20L AS rhs"


def check_join_plan(request, kind):
    expected = Join(SQL(LEFT), SQL(RIGHT), "id", kind).plan(None)
    # PySpark assigns local plan IDs. No expression references them here.
    for relation in (expected, expected.join.left, expected.join.right):
        relation.ClearField("common")
    assert request.plan.root.limit.limit == 101
    actual = request.plan.root.limit.input
    assert actual == expected, (actual, expected)


WRITE_CASES = {"lost_write", "denied_write", "cleanup_write", "invalid_write"}


class Peer(rpc.SparkConnectServiceServicer):
    def __init__(self, mode):
        self.mode = mode
        self.events = []

    def AnalyzePlan(self, request, context):
        self.events.append(request)
        context.abort(grpc.StatusCode.UNIMPLEMENTED, "unexpected analysis")

    def ExecutePlan(self, request, context):
        self.events.append(request)
        if self.mode == "declined":
            context.abort(grpc.StatusCode.UNIMPLEMENTED, "reattachment disabled")
        ids = dict(session_id=request.session_id, operation_id=request.operation_id)
        if self.mode.startswith("join_"):
            if self.mode != "join_no_schema":
                schema = pa.schema([pa.field(n, pa.int64(), nullable=False) for n in ("id", "lhs", "rhs")])
                data = encode(pa.Table.from_arrays([[1], [10], [20]], schema=schema))
                chunk = pb.ExecutePlanResponse.ArrowBatch(row_count=1, start_offset=0, data=data)
                yield pb.ExecutePlanResponse(**ids, response_id="1", arrow_batch=chunk)
            yield pb.ExecutePlanResponse(**ids, response_id="2",
                                         result_complete=pb.ExecutePlanResponse.ResultComplete())
            return
        if self.mode == "projected":
            for i, name in enumerate(("cents", "other")):
                schema = pa.schema([pa.field(n, pa.int64(), nullable=False) for n in ("id", name)])
                data = encode(pa.Table.from_arrays([[2], [200]], schema=schema))
                chunk = pb.ExecutePlanResponse.ArrowBatch(row_count=1, start_offset=i, data=data)
                yield pb.ExecutePlanResponse(**ids, response_id=str(i), arrow_batch=chunk)
            yield pb.ExecutePlanResponse(**ids, response_id="2",
                                         result_complete=pb.ExecutePlanResponse.ResultComplete())
            return
        if self.mode in WRITE_CASES:
            if self.mode == "denied_write":
                context.abort(grpc.StatusCode.PERMISSION_DENIED, "private destination")
            if self.mode == "invalid_write":
                context.abort(grpc.StatusCode.INVALID_ARGUMENT, "private format")
            yield pb.ExecutePlanResponse(**ids, response_id="1",
                                         result_complete=pb.ExecutePlanResponse.ResultComplete())
            if self.mode == "lost_write":
                context.abort(grpc.StatusCode.UNAVAILABLE, "lost final status")
            return
        size = {"empty": 0, "limit": 101}.get(self.mode, 1)
        data = b"bad IPC" if self.mode == "decode" else batch(size)
        chunk = pb.ExecutePlanResponse.ArrowBatch(row_count=size, data=data)
        if self.mode in ("twice", "changed", "missing"):
            ids["server_side_session_id"] = "server"
        if self.mode == "offset":
            chunk.start_offset = -1
        if self.mode == "count":
            chunk.row_count = 999
        if self.mode == "fragment":
            chunk.chunk_index = 0
            chunk.num_chunks_in_batch = 2
        yield pb.ExecutePlanResponse(**ids, response_id="1", arrow_batch=chunk)
        if self.mode in ("gap", "contiguous", "late_count"):
            chunk.start_offset = 2 if self.mode == "gap" else 1
            if self.mode == "late_count":
                chunk.row_count = -1
            yield pb.ExecutePlanResponse(**ids, response_id="1b", arrow_batch=chunk)
        if self.mode == "changed":
            ids["server_side_session_id"] = "other"
        if self.mode == "missing":
            ids.pop("server_side_session_id")
        if self.mode == "wrong_session":
            ids["session_id"] = "other"
        if self.mode == "wrong_op":
            ids["operation_id"] = "other"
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
        if self.mode in ("release", "decode", "cleanup_write"):
            context.abort(grpc.StatusCode.INTERNAL, "release refused")
        return pb.ReleaseExecuteResponse(session_id=request.session_id,
                                         server_side_session_id=request.client_observed_server_side_session_id,
                                         operation_id=request.operation_id)

    def ReleaseSession(self, request, context):
        self.events.append(request)
        return pb.ReleaseSessionResponse(session_id=request.session_id,
                                         server_side_session_id="server" if self.mode == "twice" else "")


def check(mode, error=None):
    peer = Peer(mode)
    with ThreadPoolExecutor(max_workers=2) as pool:
        server = grpc.server(pool)
        rpc.add_SparkConnectServiceServicer_to_server(peer, server)
        port = server.add_insecure_port("127.0.0.1:0")
        server.start()
        try:
            command = "dependent" if mode == "twice" else "sql"
            args = [sys.argv[1], "--port", str(port), command, "SELECT 0L"]
            if mode in WRITE_CASES:
                args = [sys.argv[2], "ignored", str(port)]
            if mode == "projected":
                args = [sys.argv[3], str(port)]
            if mode.startswith("join_"):
                kind = "left" if mode == "join_left" else "inner"
                args = [sys.argv[4], str(port), kind, LEFT, RIGHT]
            result = subprocess.run(args,
                                    capture_output=True, close_fds=False, timeout=30)
        finally:
            server.stop(0).wait()
    if mode.startswith("join_"):
        assert [type(e) for e in peer.events] == [
            pb.ExecutePlanRequest, pb.ReleaseExecuteRequest, pb.ReleaseSessionRequest], peer.events
        check_join_plan(peer.events[0], kind)
    if error:
        assert result.returncode == 1 and not result.stdout and error in result.stderr, (mode, result)
    elif mode.startswith("join_"):
        assert result.returncode == 0 and result.stdout == b"1\t10\t20\n", result
    else:
        assert result.returncode == 0 and result.stdout == {"empty": b"", "contiguous": b"0\n0\n"}.get(mode, b"0\n"), (mode, result)
    if mode in ("changed", "missing", "wrong_session"):
        assert len(peer.events) == 1, mode
        return
    if mode == "twice":
        assert not peer.events[0].HasField("client_observed_server_side_session_id")
        assert peer.events[2].client_observed_server_side_session_id == "server"
    if mode in WRITE_CASES:
        assert b"private" not in result.stderr
        assert peer.events[0].plan.command.write_operation.input.HasField("aggregate")
    if mode == "projected":
        project = peer.events[0].plan.root.limit.input.project
        assert [e.unresolved_attribute.unparsed_identifier for e in project.expressions] == ["`id`", "`cents`"]
        assert project.input.HasField("sort")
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
check("count", b"row count")
check("late_count", b"row count")
check("offset", b"offset")
check("gap", b"offset")
check("contiguous")
check("fragment", b"chunked")
check("changed", b"session changed")
check("missing", b"session changed")
check("wrong_session", b"session changed")
check("wrong_op", b"unexpected Spark operation")
check("lost_write", b"write outcome unknown")
check("denied_write", b"write outcome unknown")
check("invalid_write", b"write outcome unknown")
check("cleanup_write", b"write completed but operation cleanup failed")
check("projected", b"missing column: cents")
check("join_inner")
check("join_left")
check("join_no_schema", b"missing result schema")
