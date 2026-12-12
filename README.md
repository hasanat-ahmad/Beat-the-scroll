# hackathon

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials
samples, guidance on mobile development, and a full API reference.

## Nearby places

On Android, run `flutter run`, open **Nearby places** from the location icon,
and allow location access. The screen sends the current coordinates to Overpass
and searches within 3 km. Distances are straight-line estimates. Pull down or
tap refresh to get a fresh location and results.

The development endpoint is [Dresel Systems Overpass for Asia](https://ovp.dresel.systems/turbo/).
It covers Pakistan and does not require an API key. For another approved Overpass instance, run
`flutter run --dart-define=OVERPASS_URL=https://your-host/api/interpreter`.
Confirm the provider with the organizers before using it for submission.

[OpenStreetMap](https://www.openstreetmap.org/copyright) coverage varies by
area. Study centres use tutoring, test-prep, training, and education-centre
tags. Addresses and opening hours appear when mapped. OpenStreetMap does not
supply ratings for this feature.

The app shell can use `NearbyPlacesScreen`. To enable persisted favourites
and reviews, pass a `PlaceFavourites` adapter for the team's repository and a
`reviewBuilder` that returns the team's review widget for a place ID.
Favourites can open the same `PlaceDetailsScreen` and omit the distance when
the current location is unavailable. Persist the `Place.id` value verbatim.
