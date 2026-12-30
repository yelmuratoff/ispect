import 'package:grpc/grpc.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_grpc/ispectify_grpc.dart';

Future<void> main() async {
  final logger = ISpectLogger();
  final channel = ClientChannel('api.example.com');

  final client = GreeterClient(
    channel,
    interceptors: [ISpectGrpcInterceptor(logger: logger)],
  );
  await client.sayHello('world');
  await channel.shutdown();
}

/// Stands in for a generated client.
class GreeterClient extends Client {
  // ignore: matching_super_parameters
  GreeterClient(super.channel, {super.interceptors});

  static final _sayHello = ClientMethod<String, String>(
    '/demo.Greeter/SayHello',
    (value) => value.codeUnits,
    String.fromCharCodes,
  );

  ResponseFuture<String> sayHello(String name) =>
      $createUnaryCall(_sayHello, name);
}
