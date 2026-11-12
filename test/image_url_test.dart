import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:halmex/core/utils/image_url.dart';

void main() {
  test('mantém URLs vazias e data URIs', () {
    expect(resolveImageUrl(null), '');
    expect(resolveImageUrl('  '), '');
    expect(
      resolveImageUrl('data:image/png;base64,AAAA'),
      'data:image/png;base64,AAAA',
    );
  });

  test('normaliza URL protocol-relative e http para https', () {
    expect(
      resolveImageUrl('//photos.enjoei.com.br/public/1.jpg'),
      kIsWeb
          ? 'https://wsrv.nl/?url=https%3A%2F%2Fphotos.enjoei.com.br%2Fpublic%2F1.jpg'
          : 'https://photos.enjoei.com.br/public/1.jpg',
    );
    expect(
      resolveImageUrl('http://images.unsplash.com/a.jpg'),
      'https://images.unsplash.com/a.jpg',
    );
  });

  test('não usa proxy para hosts com CORS liberado', () {
    expect(
      resolveImageUrl('https://images.unsplash.com/a.jpg'),
      'https://images.unsplash.com/a.jpg',
    );
    expect(
      resolveImageUrl('https://i.ytimg.com/vi/abc/hqdefault.jpg'),
      'https://i.ytimg.com/vi/abc/hqdefault.jpg',
    );
  });

  test('usa proxy na web para hosts sem CORS', () {
    if (!kIsWeb) {
      expect(
        resolveImageUrl('https://photos.enjoei.com.br/public/1.jpg'),
        'https://photos.enjoei.com.br/public/1.jpg',
      );
      return;
    }
    expect(
      resolveImageUrl('https://photos.enjoei.com.br/public/1.jpg'),
      'https://wsrv.nl/?url=https%3A%2F%2Fphotos.enjoei.com.br%2Fpublic%2F1.jpg',
    );
    expect(
      resolveImageUrl('https://scontent.fbcdn.net/v/image.jpg'),
      'https://wsrv.nl/?url=https%3A%2F%2Fscontent.fbcdn.net%2Fv%2Fimage.jpg',
    );
  });
}
