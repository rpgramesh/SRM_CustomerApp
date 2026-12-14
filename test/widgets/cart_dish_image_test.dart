import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:restaurant_app/widgets/dish_image.dart';

void main() {
  testWidgets('Aloo Puri raster asset is rendered as an image',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 80,
          height: 80,
          child: DishImage(
            imageUrl: 'assets/images/aloopuri.svg',
            dishName: 'Aloo Puri',
          ),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
  });

  testWidgets('Butter Chicken raster asset is rendered as an image',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 80,
          height: 80,
          child: DishImage(
            imageUrl: 'assets/images/butter_chicken.svg',
            dishName: 'Butter Chicken',
          ),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
  });
}
