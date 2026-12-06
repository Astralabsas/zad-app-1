/// The photo of a dish, from the server's shared cache.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/features/recipes/domain/dish_photo.dart';

/// The Pexels photo for the dish called `name`, or null when there is none, no
/// key on the server, or the call fails. Never throws: the screen then shows
/// its fallback.
// ignore: specify_nonobvious_property_types, the family type is not exported.
final dishPhotoProvider = FutureProvider.autoDispose.family<DishPhoto?, String>(
  (ref, name) async {
    final dish = name.trim();
    if (dish.isEmpty) return null;
    try {
      final response = await invokeEdge(
        ref.watch(supabaseClientProvider),
        'zad-core-intelligence',
        body: <String, dynamic>{
          'action': 'dish_image',
          'payload': <String, dynamic>{'name': dish},
        },
      );
      final data = response.data;
      return data is Map ? DishPhoto.fromJson(data['image']) : null;
    } on Object {
      return null;
    }
  },
);
