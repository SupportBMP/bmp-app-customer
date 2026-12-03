/// Realistic BMP_BE payloads shared by the widget tests.
library;

import 'fake_api.dart';

const locations = [
  {'_id': 'loc-blr', 'locationName': 'Bangalore'},
  {'_id': 'loc-pune', 'locationName': 'Pune'},
  {'_id': 'loc-del', 'locationName': 'Delhi'},
  {'_id': 'loc-kol', 'locationName': 'Kolkata'},
  {'_id': '67eabe7700d779b9cf799b27', 'locationName': 'E-Pooja'},
];

const languages = [
  {'_id': 'lang-hi', 'languageName': 'Hindi'},
  {'_id': 'lang-ta', 'languageName': 'Tamil'},
];

const categories = [
  {'_id': 'cat-1', 'subCategoryName': 'Griha Pravesh', 'slug': 'griha-pravesh', 'imageLink': '/images/Poojas1.jpg'},
  {'_id': 'cat-2', 'subCategoryName': 'Havan', 'slug': 'havan', 'imageLink': 'https://cdn.test/havan.jpg'},
];

Map<String, dynamic> pooja([int i = 1]) => {
      '_id': 'pooja-$i',
      'name': 'Satyanarayan Puja $i',
      'slug': 'satyanarayan-puja-$i',
      'price': 2100 + i,
      'startingPrice': 2100 + i,
      'rating': 4.8,
      'reviewCount': 120,
      'shortDescription': 'Blessings for prosperity',
      'description': '<p>Intro</p><h3>Rituals Performed</h3><ul>'
          '<li><strong>Ganesh Puja</strong> – Removes obstacles</li>'
          '<li><strong>Kalash Sthapana</strong> – Invoking deities</li>'
          '<li><strong>Katha</strong> – The story</li></ul>',
      'media': [
        {'mediaUrl': 'https://cdn.test/p$i.jpg', 'mediaType': 'image'},
      ],
      'category': {'slug': 'havan', 'subCategoryName': 'Havan'},
      'duration': '2 hours',
      'faqs': <String>[],
    };

final user = <String, dynamic>{
  '_id': 'user-1',
  'userName': 'Asha',
  'phone': '9876543210',
  'email': 'asha@example.com',
  'userType': 1,
  'isEmailVerified': true,
};

/// Answers the calls every site page makes on load.
void routeCommon({bool signedIn = false}) {
  FakeApi.on('/pooja-locations', locations);
  FakeApi.on('/pooja-languages', languages);
  FakeApi.on('/pooja-global/home-v2', {'generalCategories': categories});
  if (signedIn) FakeApi.on('/auth', user, method: 'GET');
}
