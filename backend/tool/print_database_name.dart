import 'package:backend/src/config/app_config.dart';

void main() {
  print(AppConfig.loadSync().mysqlDatabase);
}
