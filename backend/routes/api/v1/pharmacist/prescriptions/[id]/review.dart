import 'package:backend/src/utils/response.dart';
import 'package:dart_frog/dart_frog.dart';

/// V5 preserves historical reviews but retires new clinical approvals.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed();
  throw AppException(
    410,
    'REVIEW_WORKFLOW_RETIRED',
    'Quy trình dược sĩ duyệt đơn cũ đã ngừng hoạt động',
  );
}
