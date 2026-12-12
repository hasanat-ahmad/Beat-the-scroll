import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/core/contracts/contracts.dart';
import 'package:hackathon/features/places/address_lookup.dart';
import 'package:hackathon/features/progress/leaderboard_screen.dart';

LeaderboardEntry _e(String id, int points) =>
    LeaderboardEntry(uid: id, displayName: id, totalPoints: points);

void main() {
  test('equal points share a rank', () {
    expect(
      rankEntries([_e('a', 90), _e('b', 50), _e('c', 50), _e('d', 10)]),
      [1, 2, 2, 4],
    );
    expect(rankEntries([]), isEmpty);
  });

  test('reverse-geocoded addresses read "Near road, area, city"', () {
    expect(
      AddressLookup.formatAddress({
        'road': 'Shiekh Dheri Road',
        'neighbourhood': 'Shiekh Dheri',
        'city': 'Abbottabad',
        'country': 'Pakistan',
      }),
      'Near Shiekh Dheri Road, Shiekh Dheri, Abbottabad',
    );
    expect(
      AddressLookup.formatAddress({'town': 'Havelian', 'suburb': 'Havelian'}),
      'Near Havelian',
    );
    expect(AddressLookup.formatAddress({'country': 'Pakistan'}), isNull);
    expect(AddressLookup.formatAddress(null), isNull);
  });
}
