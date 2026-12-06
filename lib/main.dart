import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'repositories/auth_repository.dart';
import 'repositories/bid_repository.dart';
import 'repositories/item_repository.dart';
import 'repositories/market_repository.dart';
import 'repositories/order_repository.dart';
import 'state/auction_state.dart';
import 'state/my_bids_state.dart';
import 'screens/auth_gate.dart';
import 'state/auth_state.dart';
import 'theme/app_theme.dart';
import 'widgets/auth_widgets.dart' show AuthColors;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(
    MultiProvider(
      providers: [
        Provider(create: (_) => OrderRepository()),
        Provider(create: (_) => MarketRepository()),
        ChangeNotifierProvider(create: (_) => AuthState(AuthRepository())),
        // Reloads the auction list whenever a different user signs in.
        ChangeNotifierProxyProvider<AuthState, AuctionState>(
          create: (_) => AuctionState(ItemRepository(), BidRepository()),
          update: (_, auth, state) => state!..setUser(auth.uid),
        ),
        // Follows the signed-in user: listens to their bids and the items
        // they bid on, from login until logout.
        ChangeNotifierProxyProvider<AuthState, MyBidsState>(
          create: (_) => MyBidsState(BidRepository(), ItemRepository()),
          update: (_, auth, state) => state!..setUser(auth.uid),
        ),
      ],
      child: const BidlyApp(),
    ),
  );
}

class BidlyApp extends StatelessWidget {
  const BidlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bidly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Adapt to any device: cap the content width on tablets/landscape
      // (centred, page colour on the sides) and keep user font-size settings
      // within a range the layouts can absorb.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler:
                mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.2),
          ),
          child: ColoredBox(
            color: AuthColors.page,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: child,
              ),
            ),
          ),
        );
      },
      home: const AuthGate(),
    );
  }
}
