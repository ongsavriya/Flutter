import 'package:flutter_test/flutter_test.dart';

import '../lib/models/hatchi_models.dart';
import '../lib/widgets/buddy_artwork.dart';

void main() {
  test('HatchiQuest test environment loads', () {
    expect(true, isTrue);
  });

  test('legacy Capy species uses the Capybud identity and artwork', () {
    expect(GameBalance.normalizeSpecies('capy'), 'capybud');
    expect(GameBalance.normalizeSpecies(' CapyBud '), 'capybud');
    expect(GameBalance.defaultNameForSpecies('capybud'), 'Capybud');
    expect(BuddyAvatar.assetFor('capy', 0), 'assets/pets/capybud1.png');
  });
}
