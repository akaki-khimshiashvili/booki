import 'package:booki/features/venues/presentation/widgets/venue_social_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> labels(List<VenueSocialLink> links) =>
      links.map((l) => l.label).toList();

  test('keeps real links to each network', () {
    final links = venueSocialLinks(
      whatsapp: '+995 555 12 34 56',
      instagramUrl: 'https://www.instagram.com/booki',
      facebookUrl: 'https://m.facebook.com/booki',
      telegramUrl: 'https://t.me/booki',
      websiteUrl: 'http://booki.ge',
      websiteLabel: 'Website',
    );
    expect(labels(links), [
      'WhatsApp',
      'Instagram',
      'Facebook',
      'Telegram',
      'Website',
    ]);
    expect(links.first.uri.toString(), 'https://wa.me/995555123456');
  });

  test('drops other schemes, wrong hosts and malformed values', () {
    final links = venueSocialLinks(
      whatsapp: 'abc',
      instagramUrl: 'intent://scan/#Intent;scheme=zxing;end',
      facebookUrl: 'https://facebook.com.evil.example/login',
      telegramUrl: 'tg://resolve?domain=booki',
      websiteUrl: 'http://[',
      websiteLabel: 'Website',
    );
    expect(links, isEmpty);
  });

  test('website may be any http(s) host but nothing else', () {
    expect(
      labels(
        venueSocialLinks(
          websiteUrl: 'javascript:alert(1)',
          websiteLabel: 'Website',
        ),
      ),
      isEmpty,
    );
  });
}
