import 'package:hive_flutter/hive_flutter.dart';

import 'app_constants.dart';


class StorageService {

  StorageService._();


  static final instance =
      StorageService._();


  late Box box;


  Future<void> initialize() async {

    await Hive.initFlutter();

    box =
        await Hive.openBox(
          AppConstants.boxName,
        );

  }


  Future<void> write(
      String key,
      dynamic value,
  ) async {

    await box.put(
      key,
      value,
    );

  }


  dynamic read(
      String key,
  ){

    return box.get(
      key,
    );

  }


  Future<void> delete(
      String key,
  ) async {

    await box.delete(
      key,
    );

  }

}
