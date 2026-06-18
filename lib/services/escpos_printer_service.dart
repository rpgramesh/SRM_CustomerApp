import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:restaurant_app/config/printer_config.dart';
import 'package:restaurant_app/models/order.dart';

class EscPosPrinter {
  final String host;
  final int port;
  final int width;
  final bool autoCut;

  EscPosPrinter({
    required this.host,
    required this.port,
    required this.width,
    required this.autoCut,
  });

  Future<void> printOrder(Order order) async {
    final socket = await Socket.connect(host, port, timeout: const Duration(seconds: 5));
    final bytes = _buildReceipt(order);
    socket.add(bytes);
    await socket.flush();
    await socket.close();
  }

  List<int> _buildReceipt(Order order) {
    final b = <int>[];
    b.addAll([27, 64]);
    b.addAll([27, 116, 0]);
    _center(b);
    _boldOn(b);
    _doubleSize(b);
    _text(b, PrinterConfig.headerTitle);
    _normalSize(b);
    _boldOff(b);
    _feed(b);
    _text(b, 'Order #${order.id}');
    _text(b, _formatDate(order.orderTime));
    _feed(b);
    _left(b);
    _text(b, _line('Item', 'Qty', 'Price'));
    _text(b, _hr());
    for (final item in order.items) {
      _text(b, _itemLine(item.name, item.quantity, item.price * item.quantity));
    }
    _text(b, _hr());
    _right(b);
    _text(b, _totalLine('Total', order.totalAmount));
    _left(b);
    _feed(b);
    _center(b);
    _text(b, 'Thank you');
    _feed(b);
    if (autoCut) {
      b.addAll([29, 86, 0]);
    }
    return b;
  }

  void _text(List<int> b, String t) {
    b.addAll(latin1.encode(_truncate(t)));
    b.add(10);
  }

  void _feed(List<int> b) {
    b.add(10);
  }

  void _center(List<int> b) {
    b.addAll([27, 97, 1]);
  }

  void _left(List<int> b) {
    b.addAll([27, 97, 0]);
  }

  void _right(List<int> b) {
    b.addAll([27, 97, 2]);
  }

  void _boldOn(List<int> b) {
    b.addAll([27, 69, 1]);
  }

  void _boldOff(List<int> b) {
    b.addAll([27, 69, 0]);
  }

  void _doubleSize(List<int> b) {
    b.addAll([29, 33, 17]);
  }

  void _normalSize(List<int> b) {
    b.addAll([29, 33, 0]);
  }

  String _formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final da = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final mi = d.minute.toString().padLeft(2, '0');
    return '$y-$m-$da $h:$mi';
  }

  String _hr() {
    return ''.padRight(width, '-');
  }

  String _line(String a, String b, String c) {
    final colA = (width * 0.6).floor();
    final colB = (width * 0.2).floor();
    final colC = width - colA - colB;
    return _pad(a, colA) + _pad(b, colB) + _pad(c, colC);
  }

  String _itemLine(String name, int qty, double price) {
    final colA = (width * 0.6).floor();
    final colB = (width * 0.2).floor();
    final colC = width - colA - colB;
    return _pad(name, colA) + _pad(qty.toString(), colB) + _pad(_money(price), colC);
  }

  String _totalLine(String label, double amount) {
    final left = label.padRight(width - 10);
    final right = _money(amount).padLeft(10);
    return left + right;
  }

  String _money(double v) {
    return v.toStringAsFixed(2);
  }

  String _pad(String s, int len) {
    final t = _truncate(s);
    if (t.length >= len) return t.substring(0, len);
    return t.padRight(len);
  }

  String _truncate(String s) {
    if (s.length <= width) return s;
    return s.substring(0, width);
  }
}

class PrinterProvider {
  static EscPosPrinter instance() {
    return EscPosPrinter(
      host: PrinterConfig.host,
      port: PrinterConfig.port,
      width: PrinterConfig.receiptWidth,
      autoCut: PrinterConfig.autoCut,
    );
  }
}
