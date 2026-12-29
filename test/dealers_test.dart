import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_chat/dealers/model/dealer_model.dart';
import 'package:task_chat/dealers/view/dealer_form_view.dart';
import 'package:task_chat/dealers/view/dealers_view.dart';
import 'package:task_chat/dealers/viewmodel/dealers_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (MethodCall methodCall) async {
            if (methodCall.method == 'read') {
              return 'test_jwt_token';
            }
            return null;
          },
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          null,
        );
  });

  group('DealersViewModel API Tests', () {
    test(
      'fetchDealers sends GET /api/users?role=dealer&page=1&limit=10&search=... with Bearer token',
      () async {
        Uri? capturedUri;
        Map<String, String>? capturedHeaders;

        final mockClient = MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 11,
                  'name': 'Apex Doors',
                  'username': 'apex_dealer',
                  'role': 'dealer',
                  'phone': '9876543210',
                  'email': 'apex@example.com',
                  'address': 'MG Road',
                  'stateId': 1,
                  'stateName': 'Kerala',
                  'districtId': 7,
                  'districtName': 'Ernakulam',
                  'isActive': true,
                },
              ],
              'pagination': {'page': 1, 'limit': 10, 'totalPages': 1},
            }),
            200,
          );
        });

        final vm = DealersViewModel(client: mockClient);
        vm.onSearchChanged('apex');
        await Future<void>.delayed(Duration.zero);

        expect(capturedUri?.path, '/api/users');
        expect(capturedUri?.queryParameters['role'], 'dealer');
        expect(capturedUri?.queryParameters['page'], '1');
        expect(capturedUri?.queryParameters['limit'], '10');
        expect(capturedUri?.queryParameters['search'], 'apex');
        expect(capturedHeaders?['Authorization'], 'Bearer test_jwt_token');
        expect(vm.dealers.length, 1);
        expect(vm.dealers.first.name, 'Apex Doors');
      },
    );

    test(
      'createDealer sends POST /api/users with exact dealer payload',
      () async {
        String? method;
        Uri? uri;
        Map<String, String>? headers;
        Map<String, dynamic>? body;

        final mockClient = MockClient((request) async {
          if (request.method == 'POST') {
            method = request.method;
            uri = request.url;
            headers = request.headers;
            body = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'data': {'id': 20, ...body!},
              }),
              201,
            );
          }
          return http.Response(jsonEncode({'data': []}), 200);
        });

        final vm = DealersViewModel(client: mockClient);
        final result = await vm.createDealer(
          const CreateDealerRequest(
            name: 'Dealer Name',
            username: 'dealer_username',
            password: 'StrongPassword123',
            phone: '9876543210',
            email: 'dealer@example.com',
            address: 'Shop Address',
            stateId: 2,
            districtId: 15,
          ),
        );

        expect(result.isSuccess, isTrue);
        expect(method, 'POST');
        expect(uri?.path, '/api/users');
        expect(headers?['Content-Type'], 'application/json');
        expect(body, {
          'name': 'Dealer Name',
          'username': 'dealer_username',
          'password': 'StrongPassword123',
          'role': 'dealer',
          'phone': '9876543210',
          'email': 'dealer@example.com',
          'address': 'Shop Address',
          'stateId': 2,
          'districtId': 15,
        });
      },
    );

    test(
      'updateDealer sends PUT /api/users/:id and toggleDealerStatus sends PATCH /api/users/:id/status',
      () async {
        final calls = <String>[];
        Map<String, dynamic>? patchBody;

        final mockClient = MockClient((request) async {
          calls.add('${request.method} ${request.url.path}');
          if (request.method == 'PATCH') {
            patchBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(jsonEncode({'success': true}), 200);
          }
          if (request.method == 'PUT') {
            return http.Response(jsonEncode({'success': true}), 200);
          }
          return http.Response(jsonEncode({'data': []}), 200);
        });

        final vm = DealersViewModel(client: mockClient);
        final updateResult = await vm.updateDealer(
          42,
          const UpdateDealerRequest(
            name: 'Updated Dealer',
            username: 'dealer_42',
            phone: '9876543210',
            email: 'u@example.com',
            address: 'New Shop',
            stateId: 1,
            districtId: 7,
          ),
        );
        expect(updateResult.isSuccess, isTrue);
        expect(calls, contains('PUT /api/users/42'));

        final toggleResult = await vm.toggleDealerStatus(
          const DealerModel(
            id: 42,
            name: 'Updated Dealer',
            username: 'dealer_42',
            role: 'dealer',
            isActive: true,
          ),
        );
        expect(toggleResult.isSuccess, isTrue);
        expect(calls, contains('PATCH /api/users/42/status'));
        expect(patchBody, {'isActive': false});
      },
    );
  });

  group('DealersView Widget Tests', () {
    testWidgets('renders Dealers list and New Dealer button in AppBar', (
      tester,
    ) async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/users') {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 5,
                  'name': 'Kochi Doors',
                  'username': 'kochi_dealer',
                  'role': 'dealer',
                  'phone': '9876543210',
                  'districtName': 'Ernakulam',
                  'stateName': 'Kerala',
                  'isActive': true,
                },
              ],
              'pagination': {'page': 1, 'limit': 10, 'totalPages': 1},
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });

      final vm = DealersViewModel(client: mockClient);

      await tester.pumpWidget(MaterialApp(home: DealersView(viewModel: vm)));
      await tester.pumpAndSettle();

      expect(find.text('Dealers'), findsOneWidget);
      expect(find.byKey(const Key('new_dealer_button')), findsOneWidget);
      expect(find.text('New Dealer'), findsOneWidget);
      expect(find.text('Kochi Doors'), findsOneWidget);

      await tester.tap(find.byKey(const Key('new_dealer_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DealerFormView), findsOneWidget);
    });
  });
}
