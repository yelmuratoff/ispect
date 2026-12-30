import 'dart:async';
import 'dart:convert';

import 'package:grpc/grpc.dart';
import 'package:protobuf/well_known_types/google/protobuf/struct.pb.dart';

Struct struct(Map<String, String> fields) =>
    Struct()..mergeFromProto3Json(fields);

Object? json(Struct value) => value.toProto3Json();

List<int> _encode(Struct value) => value.writeToBuffer();

/// The calls a server holds open until the test releases them.
class Gate {
  final received = Completer<void>();
  final release = Completer<void>();
}

class EchoService extends Service {
  EchoService(Gate gate) {
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Unary',
        (ServiceCall call, Future<Struct> request) async {
          call.headers?['x-header'] = 'head';
          call.trailers?['x-trailer'] = 'tail';
          return request;
        },
        false,
        false,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Fail',
        (ServiceCall call, Future<Struct> request) async {
          await request;
          call.trailers?['x-trailer'] = 'tail';
          throw const GrpcError.permissionDenied(
            'rejected password=synthetic-secret-message',
          );
        },
        false,
        false,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Slow',
        (ServiceCall call, Future<Struct> request) async {
          final value = await request;
          if (!gate.received.isCompleted) gate.received.complete();
          await gate.release.future;
          return value;
        },
        false,
        false,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Down',
        (ServiceCall call, Future<Struct> request) async* {
          final value = await request;
          for (var i = 0; i < 3; i++) {
            yield value;
          }
        },
        false,
        true,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Up',
        (ServiceCall call, Stream<Struct> requests) async =>
            (await requests.toList()).last,
        true,
        false,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<Struct, Struct>(
        'Bidi',
        (ServiceCall call, Stream<Struct> requests) async* {
          await for (final request in requests) {
            yield request;
          }
        },
        true,
        true,
        Struct.fromBuffer,
        _encode,
      ),
    );
    $addMethod(
      ServiceMethod<String, String>(
        'Text',
        (ServiceCall call, Future<String> request) async => request,
        false,
        false,
        utf8.decode,
        utf8.encode,
      ),
    );
  }

  @override
  String get $name => 'demo.Echo';
}

class EchoClient extends Client {
  // ignore: matching_super_parameters
  EchoClient(super.channel, {super.interceptors});

  ClientMethod<Struct, Struct> _method(String name) =>
      ClientMethod('/demo.Echo/$name', _encode, Struct.fromBuffer);

  ResponseFuture<Struct> unary(
    String name,
    Struct request, {
    CallOptions? options,
  }) => $createUnaryCall(_method(name), request, options: options);

  ResponseStream<Struct> stream(String name, Stream<Struct> requests) =>
      $createStreamingCall(_method(name), requests);

  ResponseFuture<String> text(String request) => $createUnaryCall(
    ClientMethod('/demo.Echo/Text', utf8.encode, utf8.decode),
    request,
  );
}

/// A server on localhost and a channel to it.
class EchoServer {
  EchoServer._(this.gate, this._server, this.channel);

  static Future<EchoServer> start() async {
    final gate = Gate();
    final server = Server.create(services: [EchoService(gate)]);
    await server.serve(address: 'localhost', port: 0);
    final channel = ClientChannel(
      'localhost',
      port: server.port!,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
    return EchoServer._(gate, server, channel);
  }

  final Gate gate;
  final Server _server;
  final ClientChannel channel;

  Future<void> stop() async {
    if (!gate.release.isCompleted) gate.release.complete();
    await channel.terminate();
    await _server.shutdown();
  }
}
