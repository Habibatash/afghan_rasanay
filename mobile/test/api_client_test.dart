import 'package:flutter_test/flutter_test.dart';
import 'package:afghan_rasanay_app/api_client.dart';

void main() {
  test('API response helpers safely handle JSON values', () {
    expect(RasanayApi.map(null), isEmpty);
    expect(RasanayApi.map({'name': 'افغان رسنۍ'})['name'], 'افغان رسنۍ');
    expect(RasanayApi.list(null), isEmpty);
    expect(RasanayApi.list([1, 2, 3]), hasLength(3));
    expect(RasanayApi.integer('42'), 42);
    expect(RasanayApi.boolean('1'), isTrue);
  });
}
