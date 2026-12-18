![1.00](poster.png)

# Bidly

Bidly is a live auction app where people bid on collectibles and electronics, and sellers auction their own items in Rwandan francs.

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter\&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart\&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-DD2C00?logo=firebase\&logoColor=white)
![Provider](https://img.shields.io/badge/State-Provider-5C6BC0)
![Cloudinary](https://img.shields.io/badge/Images-Cloudinary-3448C5?logo=cloudinary\&logoColor=white)

## Demo

[![Watch the demo](https://img.youtube.com/vi/sCP52Smtci4/maxresdefault.jpg)](https://www.youtube.com/watch?v=sCP52Smtci4)

## Download

[Download the APK](https://github.com/ruthiz18/bidly/releases/latest)

## Features

* Sign up and log in with email, with email verification and password reset

* Browse and search live auctions with countdown timers

* Place bids and see the highest bid update live

* Set a maximum and let auto-bid raise your offer for you

* Buy an item instantly with Buy Now

* Get alerted when someone outbids you

* Save items to a watchlist

* List an item with photos, a starting price, a reserve price and a Buy Now price

* Track your bids, your sales and your earnings

* Follow an order from payment to delivery, and chat with the other person

* Edit your profile and profile picture

Payments are a demo: no payment provider is connected and no money is charged.

## Screenshots

<img src="screenshots/login.png" width="250" alt="Log in"> <img src="screenshots/home.png" width="250" alt="Home"> <img src="screenshots/item.png" width="250" alt="Auction details">

<img src="screenshots/my-bids.png" width="250" alt="My Bids"> <img src="screenshots/sell.png" width="250" alt="List an item"> <img src="screenshots/profile.png" width="250" alt="Profile">

## How it is built

| Part             | What is used                                                                    |
| ---------------- | ------------------------------------------------------------------------------- |
| App              | Flutter and Dart                                                                |
| Accounts         | Firebase Authentication                                                         |
| Database         | Cloud Firestore, protected by security rules                                    |
| Server logic     | Cloud Functions (TypeScript): auto-bid, closing auctions, orders, notifications |
| Notifications    | Firebase Cloud Messaging                                                        |
| Photos           | Cloudinary                                                                      |
| State management | Provider                                                                        |
| Charts           | fl\_chart                                                                       |

### Layers

Screens show the data, state classes hold it, repositories read and write it, and models describe it.

```
lib/
  main.dart        App entry point and providers
  screens/         One file per screen
  widgets/         Reusable UI parts
  state/           Provider classes: auth, auctions, my bids
  repositories/    All Firestore and Firebase Auth access
  services/        Image upload and push notifications
  models/          User, item, bid, order
  theme/           Colours and text sizes
  utils/           Fees and time formatting
functions/         Cloud Functions
firestore.rules    Database security rules
test/              Unit tests
```

## Run it yourself

### What you need

* [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.13.7 or newer

* An Android phone or emulator

* A [Firebase](https://console.firebase.google.com) project

### 1. Clone the project

```bash
git clone https://github.com/ruthiz18/bidly.git
cd bidly
flutter pub get
```

### 2. Set up Firebase

1. In your Firebase project, add an Android app with the package name `com.example.bidly`.
2. Download `google-services.json` and put it in `android/app/`.
3. Turn on **Authentication** with the Email/Password method.
4. Create a **Cloud Firestore** database.
5. Install the Firebase CLI, then publish the security rules and indexes:

```bash
npm install -g firebase-tools
firebase login
firebase deploy --only firestore --project YOUR_PROJECT_ID
```

### 3. Set up photo uploads

Create a free [Cloudinary](https://cloudinary.com) account with an unsigned upload preset. Put your cloud name and preset name in `lib/services/cloudinary_service.dart`.

### 4. Deploy the Cloud Functions (optional)

Auto-bid, push notifications, automatic closing of auctions, demo payment and "sign out everywhere" need the functions. They require Firebase's Blaze plan.

```bash
npm --prefix functions install
firebase deploy --only functions --project YOUR_PROJECT_ID
```

To try the order flow with demo payments, add `PAYMENTS_DEMO=true` to `functions/.env` before deploying.

### 5. Run the app

```bash
flutter run
```

## Author

**Name: Ruth Izukondi Student\_id: 26880**
