import 'package:dio/dio.dart';
import 'package:ispect/ispect.dart';
import 'package:ispect_example/src/demo/demo_app_tools.dart';
import 'package:material_ui/material_ui.dart';

enum _PaymentStatus { idle, sending, paid, failed }

/// A small flow with a bug in it, to try the bug report on.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({required this.dio, required this.settings, super.key});

  static const routeName = '/checkout';

  final Dio dio;
  final DemoSettings settings;

  static Route<void> route({
    required Dio dio,
    required DemoSettings settings,
  }) =>
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => CheckoutPage(dio: dio, settings: settings),
      );

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  _PaymentStatus _status = _PaymentStatus.idle;
  ISpectLogData? _failure;

  Future<void> _pay() async {
    final settings = widget.settings;
    setState(() => _status = _PaymentStatus.sending);
    var status = _PaymentStatus.paid;
    try {
      await widget.dio.post<Object?>(
        settings.paymentFails ? '/http/500' : '/http/200',
        data: {
          'items': settings.cartItems,
          'discountPercent': settings.discountPercent,
          'environment': settings.environment.name,
        },
      );
      ISpect.logger.good('Order paid');
    } on DioException catch (error, stackTrace) {
      status = _PaymentStatus.failed;
      ISpect.logger.handle(
        exception: error,
        stackTrace: stackTrace,
        message: 'Payment failed',
      );
      _failure = ISpect.logger.history.lastOrNull;
    }
    if (mounted) setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: ListenableBuilder(
          listenable: widget.settings,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ISpectMask(
                masked: false,
                child: _Cart(settings: widget.settings),
              ),
              const SizedBox(height: 16),
              const TextField(
                key: ValueKey('checkout-card-number'),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Card number',
                  helperText: 'Any digits. The report never contains them.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('checkout-pay'),
                onPressed: _status == _PaymentStatus.sending ||
                        widget.settings.cartItems == 0
                    ? null
                    : _pay,
                child: const Text('Pay'),
              ),
              const SizedBox(height: 16),
              _PaymentResult(
                status: _status,
                onReport: () => ISpect.openBugReport(about: _failure),
              ),
            ],
          ),
        ),
      );
}

class _Cart extends StatelessWidget {
  const _Cart({required this.settings});

  static const _itemPrice = 40;

  final DemoSettings settings;

  @override
  Widget build(BuildContext context) {
    final items = settings.cartItems;
    final total = items * _itemPrice * (100 - settings.discountPercent) / 100;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.headphones),
            title: const Text('Headphones'),
            subtitle: const Text('\$$_itemPrice each'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const ValueKey('checkout-remove-item'),
                  tooltip: 'Remove one',
                  onPressed: items == 0 ? null : () => settings.cartItems--,
                  icon: const Icon(Icons.remove),
                ),
                Text('$items'),
                IconButton(
                  key: const ValueKey('checkout-add-item'),
                  tooltip: 'Add one',
                  onPressed: () => settings.cartItems++,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          ListTile(
            title: Text('Total: \$${total.toStringAsFixed(2)}'),
            subtitle: Text(
              'Discount ${settings.discountPercent}%, '
              '${settings.environment.name}',
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentResult extends StatelessWidget {
  const _PaymentResult({required this.status, required this.onReport});

  final _PaymentStatus status;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return switch (status) {
      _PaymentStatus.idle => const SizedBox.shrink(),
      _PaymentStatus.sending => const LinearProgressIndicator(
          semanticsLabel: 'Sending the payment',
        ),
      _PaymentStatus.paid => Text(
          'Paid. Thank you!',
          style: TextStyle(color: colors.primary),
        ),
      _PaymentStatus.failed => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The payment did not go through.',
              style: TextStyle(color: colors.error),
            ),
            TextButton.icon(
              key: const ValueKey('checkout-report-bug'),
              onPressed: onReport,
              icon: const Icon(Icons.bug_report_outlined),
              label: const Text('Report a bug'),
            ),
          ],
        ),
    };
  }
}
