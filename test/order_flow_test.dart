import 'package:bidly/models/item.dart';
import 'package:bidly/models/order.dart';
import 'package:bidly/utils/fees.dart';
import 'package:flutter_test/flutter_test.dart';

AppOrder order({
  OrderStatus status = OrderStatus.awaitingPayment,
  DateTime? created,
  int amount = 100000,
}) => AppOrder(
  itemId: 'i1',
  itemTitle: 'Watch',
  sellerId: 's1',
  sellerName: 'Sam',
  buyerId: 'b1',
  buyerName: 'Bea',
  amount: amount,
  status: status,
  createdAt: created,
);

void main() {
  group('Fees', () {
    test('adds up the three fees', () {
      const f = Fees(100000);
      expect(f.finalValueFee, 5000);
      expect(f.processingFee, 2900 + 400);
      expect(f.total, 5000 + 3300 + 1500);
      expect(f.net, 100000 - 9800);
    });

    test('net never goes below zero', () {
      expect(const Fees(1000).net, 0);
    });
  });

  group('OrderStatus', () {
    test('wire names round-trip', () {
      for (final s in OrderStatus.values) {
        expect(OrderStatusX.parse(s.wire), s);
      }
    });

    test('unknown status falls back to awaiting payment', () {
      expect(OrderStatusX.parse(null), OrderStatus.awaitingPayment);
      expect(OrderStatusX.parse('???'), OrderStatus.awaitingPayment);
    });
  });

  group('AppOrder', () {
    test('payment is overdue only after the window and only while unpaid', () {
      final old = DateTime.now().subtract(const Duration(hours: 49));
      final fresh = DateTime.now().subtract(const Duration(hours: 1));
      expect(order(created: old).paymentOverdue, true);
      expect(order(created: fresh).paymentOverdue, false);
      expect(order(created: old, status: OrderStatus.paid).paymentOverdue, false);
      expect(order().paymentOverdue, false); // no timestamp yet
    });

    test('knows who is buyer and seller', () {
      final o = order();
      expect(o.isBuyer('b1'), true);
      expect(o.isSeller('b1'), false);
      expect(o.isSeller('s1'), true);
      expect(o.isBuyer(null), false);
    });

    test('seller net matches the fee schedule', () {
      expect(order(amount: 100000).sellerNet, const Fees(100000).net);
    });
  });

  group('Item server status', () {
    Item make(String? status, {bool open = true, bool bidder = true}) => Item(
      id: 'x',
      sellerId: 's',
      sellerName: 'S',
      title: 't',
      description: 'd',
      startingPrice: 5000,
      highestBid: 9000,
      highestBidderId: bidder ? 'b' : null,
      endTime: DateTime.now().add(Duration(hours: open ? 1 : -1)),
      status: status,
    );

    test('server verdict closes the item and decides sold', () {
      expect(make('sold').isClosed, true);
      expect(make('sold').isSold, true);
      expect(make('unsold').isSold, false);
      expect(make('unsold').isUnsold, true);
    });

    test('before settlement the clock and data decide', () {
      expect(make('open').isClosed, false);
      expect(make(null, open: false).isSold, true);
      expect(make(null, open: false, bidder: false).isSold, false);
    });

    test('new listings start as open', () {
      expect(make('open').toCreateMap()['status'], 'open');
    });
  });

  group('Item.relisted', () {
    test('is a fresh bid-free copy', () {
      final old = Item(
        id: 'old',
        sellerId: 's1',
        sellerName: 'Sam',
        title: 'Watch',
        description: 'Nice',
        startingPrice: 5000,
        highestBid: 9000,
        highestBidderId: 'b1',
        highestBidderName: 'Bea',
        bidCount: 3,
        reservePrice: 20000,
        endTime: DateTime.now().subtract(const Duration(days: 1)),
      );
      final end = DateTime.now().add(const Duration(days: 7));
      final copy = old.relisted(end);
      expect(copy.id, '');
      expect(copy.highestBid, 5000);
      expect(copy.highestBidderId, isNull);
      expect(copy.bidCount, 0);
      expect(copy.boughtNow, false);
      expect(copy.reservePrice, 20000);
      expect(copy.endTime, end);
      expect(copy.isClosed, false);
    });
  });
}
