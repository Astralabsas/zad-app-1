// The home greets the customer by the name they asked for in «أناديك بإيه؟»,
// not the sign-up name (emulator, 2026-11-12: «أهلاً يا SaudiTest» for an
// account that asked to be called something else).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad/shared/profile/application/call_name.dart';
import 'package:zad/shared/profile/application/profile_controller.dart';

class _Profile extends ProfileController {
  new(this.view);
  final ProfileView view;
  @override
  ProfileView build() => view;
}

void main() {
  test('the chosen name wins over the account name', () {
    expect(callNameFrom(preferred: 'أبو فهد', account: 'SaudiTest'), 'أبو فهد');
  });

  test('a blank choice falls back to the account name', () {
    expect(callNameFrom(preferred: '  ', account: ' سارة '), 'سارة');
    expect(callNameFrom(account: 'سارة'), 'سارة');
  });

  test('nothing known is null, so the header shows its placeholder', () {
    expect(callNameFrom(), isNull);
    expect(callNameFrom(preferred: '', account: ''), isNull);
  });

  test('an email local part is never a name', () {
    final c = ProviderContainer(
      overrides: [
        profileControllerProvider.overrideWith(
          () => _Profile(const ProfileView(email: 'qa-test-ui1@example.com')),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(customerCallNameProvider), isNull);
  });

  test('the account name is what every surface gets', () {
    final c = ProviderContainer(
      overrides: [
        profileControllerProvider.overrideWith(
          () => _Profile(const ProfileView(name: 'QA', email: 'x@y.z')),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(customerCallNameProvider), 'QA');
  });
}
