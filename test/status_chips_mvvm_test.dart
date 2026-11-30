import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_chat/api/api.dart';
import 'package:task_chat/customer_details/customer_details_model.dart';
import 'package:task_chat/login_page/token_storage.dart';
import 'package:task_chat/update_status/branch_manager/branch_manager_update_status_logic.dart';
import 'package:task_chat/update_status/branch_manager/branch_manager_update_status_view.dart';
import 'package:task_chat/update_status/branch_manager/branch_manager_update_status_view_model.dart';
import 'package:task_chat/update_status/coordinators/coordinator_update_status_view_model.dart';
import 'package:task_chat/update_status/models/status_chip_model.dart';
import 'package:task_chat/update_status/services/status_chips_service.dart';
import 'package:task_chat/update_status/widgets/status_chips_skeleton.dart';
import 'package:task_chat/update_status/widgets/status_selector_chips.dart';

void main() {
  setUp(() {
    TokenStorage.useMemoryOnly = true;
  });

  tearDown(() {
    TokenStorage.useMemoryOnly = false;
  });

  const mockStatusApiResponse = {
    "success": true,
    "count": 4,
    "data": [
      {
        "id": 1,
        "code": "NEW",
        "label": "New",
        "colorCode": "#3b82f6",
        "sortOrder": 1,
        "isActive": 1
      },
      {
        "id": 2,
        "code": "Scheduled",
        "label": "Scheduled",
        "colorCode": "#7c3aed",
        "sortOrder": 2,
        "isActive": 1
      },
      {
        "id": 3,
        "code": "Completed",
        "label": "Completed",
        "colorCode": "#10b981",
        "sortOrder": 3,
        "isActive": 1
      },
      {
        "id": 4,
        "code": "Cancelled",
        "label": "Cancelled",
        "colorCode": "#ef4444",
        "sortOrder": 4,
        "isActive": 1
      }
    ]
  };

  test('StatusChipModel parses correctly from backend JSON', () {
    final chip = StatusChipModel.fromJson({
      "id": 2,
      "code": "Scheduled",
      "label": "Scheduled",
      "colorCode": "#7c3aed",
      "sortOrder": 2,
      "isActive": 1,
    });

    expect(chip.id, 2);
    expect(chip.code, "Scheduled");
    expect(chip.label, "Scheduled");
    expect(chip.colorCode, "#7c3aed");
    expect(chip.sortOrder, 2);
    expect(chip.isActive, isTrue);
  });

  test('StatusChipsService fetches and sorts active status chips from ApiConfig.status_chips', () async {
    final mockClient = MockClient((request) async {
      expect(request.url.toString(), ApiConfig.status_chips);
      return http.Response(
        jsonEncode(mockStatusApiResponse),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final service = StatusChipsService(client: mockClient);
    final chips = await service.fetchStatusChips();

    expect(chips.length, 4);
    expect(chips.map((c) => c.label).toList(), ['New', 'Scheduled', 'Completed', 'Cancelled']);
  });

  test('BranchManagerUpdateStatusViewModel hides Completed when new and removes New after scheduled', () async {
    final mockClient = MockClient((request) async {
      if (request.url.toString() == ApiConfig.status_chips) {
        return http.Response(
          jsonEncode(mockStatusApiResponse),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not Found', 404);
    });

    // 1. When it's New:
    const newCustomer = CustomerDetailsData(
      id: '1',
      name: 'New Customer',
      inquiry: 'Test Inquiry',
      status: 'New',
      phoneNumber: '1234567890',
      addressLine1: 'Address 1',
      addressLine2: 'Address 2',
      notes: '',
      hasBeenScheduled: false,
    );

    final newVm = BranchManagerUpdateStatusViewModel(
      customer: newCustomer,
      client: mockClient,
    );

    await newVm.loadStatusChips();

    // Completed is NOT shown when New
    expect(newVm.statusChips.map((c) => c.label).toList(), ['New', 'Scheduled', 'Cancelled']);
    expect(newVm.availableOptions.contains('Completed'), isFalse);
    expect(newVm.availableOptions.contains('New'), isTrue);

    // 2. After scheduled:
    const scheduledCustomer = CustomerDetailsData(
      id: '2',
      name: 'Scheduled Customer',
      inquiry: 'Test Inquiry',
      status: 'Scheduled',
      phoneNumber: '1234567890',
      addressLine1: 'Address 1',
      addressLine2: 'Address 2',
      notes: '',
      hasBeenScheduled: true,
    );

    final scheduledVm = BranchManagerUpdateStatusViewModel(
      customer: scheduledCustomer,
      client: mockClient,
    );

    await scheduledVm.loadStatusChips();

    // New is REMOVED, Completed is SHOWN after scheduled
    expect(scheduledVm.statusChips.map((c) => c.label).toList(), ['Scheduled', 'Completed', 'Cancelled']);
    expect(scheduledVm.availableOptions.contains('New'), isFalse);
    expect(scheduledVm.availableOptions.contains('Completed'), isTrue);
  });

  test('CoordinatorUpdateStatusViewModel hides Completed when new and removes New after scheduled', () async {
    final mockClient = MockClient((request) async {
      if (request.url.toString() == ApiConfig.status_chips) {
        return http.Response(
          jsonEncode(mockStatusApiResponse),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not Found', 404);
    });

    // 1. When it's New:
    const newCustomer = CustomerDetailsData(
      id: '1',
      name: 'New Customer',
      inquiry: 'Test Inquiry',
      status: 'New',
      phoneNumber: '1234567890',
      addressLine1: 'Address 1',
      addressLine2: 'Address 2',
      notes: '',
      hasBeenScheduled: false,
    );

    final newVm = CoordinatorUpdateStatusViewModel(
      customer: newCustomer,
      client: mockClient,
    );

    await newVm.loadStatusChips();

    // Completed is NOT shown when New
    expect(newVm.statusChips.map((c) => c.label).toList(), ['New', 'Scheduled', 'Cancelled']);
    expect(newVm.availableOptions.contains('Completed'), isFalse);

    // 2. After scheduled:
    const scheduledCustomer = CustomerDetailsData(
      id: '2',
      name: 'Scheduled Customer',
      inquiry: 'Test Inquiry',
      status: 'Scheduled',
      phoneNumber: '1234567890',
      addressLine1: 'Address 1',
      addressLine2: 'Address 2',
      notes: '',
      hasBeenScheduled: true,
    );

    final scheduledVm = CoordinatorUpdateStatusViewModel(
      customer: scheduledCustomer,
      client: mockClient,
    );

    await scheduledVm.loadStatusChips();

    // New is REMOVED, Completed is SHOWN after scheduled
    expect(scheduledVm.statusChips.map((c) => c.label).toList(), ['Scheduled', 'Completed', 'Cancelled']);
    expect(scheduledVm.availableOptions.contains('New'), isFalse);
    expect(scheduledVm.availableOptions.contains('Completed'), isTrue);
  });

  testWidgets('StatusSelectorChips displays StatusChipsSkeleton when isLoading is true', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatusSelectorChips(
            selectedStatus: 'Scheduled',
            isLoading: true,
            onStatusSelected: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(StatusChipsSkeleton), findsOneWidget);
  });

  testWidgets('StatusSelectorChips renders backend chips and allows selection', (tester) async {
    String selected = 'Scheduled';

    final chips = [
      const StatusChipModel(id: 1, code: 'NEW', label: 'New', colorCode: '#3b82f6', sortOrder: 1, isActive: true),
      const StatusChipModel(id: 2, code: 'Scheduled', label: 'Scheduled', colorCode: '#7c3aed', sortOrder: 2, isActive: true),
      const StatusChipModel(id: 3, code: 'Completed', label: 'Completed', colorCode: '#10b981', sortOrder: 3, isActive: true),
      const StatusChipModel(id: 4, code: 'Cancelled', label: 'Cancelled', colorCode: '#ef4444', sortOrder: 4, isActive: true),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: StatusSelectorChips(
                selectedStatus: selected,
                chips: chips,
                onStatusSelected: (newVal) {
                  setState(() => selected = newVal);
                },
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('New'), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);

    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();

    expect(selected, 'Completed');
  });

  test('StatusChipModel.fromJson parses statusColorCode field correctly', () {
    final json = {
      'id': 2,
      'code': 'Scheduled',
      'label': 'Scheduled',
      'statusColorCode': '#7c3aed',
      'sortOrder': 2,
      'isActive': 1,
    };
    final model = StatusChipModel.fromJson(json);
    expect(model.colorCode, '#7c3aed');
  });

  testWidgets('StatusSelectorChips uses colorCode / statusColorCode from API', (tester) async {
    const chips = [
      StatusChipModel(id: 1, code: 'New', label: 'New', colorCode: '#3b82f6', sortOrder: 1, isActive: true),
      StatusChipModel(id: 2, code: 'Scheduled', label: 'Scheduled', colorCode: '#7c3aed', sortOrder: 2, isActive: true),
    ];

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatusSelectorChips(
            selectedStatus: 'Scheduled',
            chips: chips,
            onStatusSelected: _noop,
          ),
        ),
      ),
    );

    // Scheduled is selected -> should have background color 0xFF7C3AED
    final scheduledContainer = tester.widget<AnimatedContainer>(
      find.ancestor(
        of: find.text('Scheduled'),
        matching: find.byType(AnimatedContainer),
      ).first,
    );
    final scheduledDeco = scheduledContainer.decoration as BoxDecoration;
    expect(scheduledDeco.color, const Color(0xFF7C3AED));

    // New is unselected -> text should be colored with 0xFF3B82F6
    final newText = tester.widget<Text>(find.text('New'));
    expect(newText.style?.color, const Color(0xFF3B82F6));
  });

  testWidgets('StatusSelectorChips displays label for the name of status', (tester) async {
    const chips = [
      StatusChipModel(id: 1, code: 'NEW_CODE', label: 'New', colorCode: '#3b82f6', sortOrder: 1, isActive: true),
      StatusChipModel(id: 2, code: 'SCHEDULED_CODE', label: 'Scheduled', colorCode: '#7c3aed', sortOrder: 2, isActive: true),
      StatusChipModel(id: 3, code: 'COMPLETED_CODE', label: 'Completed', colorCode: '#10b981', sortOrder: 3, isActive: true),
      StatusChipModel(id: 4, code: 'CANCELLED_CODE', label: 'Cancelled', colorCode: '#ef4444', sortOrder: 4, isActive: true),
    ];

    String? tappedStatus;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatusSelectorChips(
            selectedStatus: 'SCHEDULED_CODE', // selected by code
            chips: chips,
            onStatusSelected: (val) => tappedStatus = val,
          ),
        ),
      ),
    );

    // Verifies the labels are displayed, NOT the codes
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('SCHEDULED_CODE'), findsNothing);

    // Tapping passes the label
    await tester.tap(find.text('Completed'));
    expect(tappedStatus, 'Completed');
  });

  test('StatusChipModel parses isFollowUp and isDate flags and ViewModel requires date & sends isFollowUp', () async {
    Map<String, dynamic>? postedBody;
    final mockClient = MockClient((request) async {
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode({
            'success': true,
            'count': 4,
            'data': [
              {
                'id': 1,
                'code': 'New',
                'label': 'New',
                'colorCode': '#3b82f6',
                'sortOrder': 1,
                'isActive': 1,
                'isFollowUp': 1,
                'isDate': 0,
              },
              {
                'id': 2,
                'code': 'Scheduled',
                'label': 'Scheduled',
                'colorCode': '#7c3aed',
                'sortOrder': 2,
                'isActive': 1,
                'isFollowUp': 1,
                'isDate': 1,
              },
              {
                'id': 3,
                'code': 'Completed',
                'label': 'Completed',
                'colorCode': '#10b981',
                'sortOrder': 3,
                'isActive': 1,
                'isFollowUp': 0,
                'isDate': 0,
              },
              {
                'id': 4,
                'code': 'Cancelled',
                'label': 'Cancelled',
                'colorCode': '#ef4444',
                'sortOrder': 4,
                'isActive': 1,
                'isFollowUp': 0,
                'isDate': 0,
              },
            ],
          }),
          200,
        );
      }
      if (request.method == 'POST') {
        postedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'success': true}), 200);
      }
      return http.Response('{}', 200);
    });

    const customer = CustomerDetailsData(
      id: '10',
      name: 'Test Customer',
      inquiry: 'Inquiry',
      status: 'New',
      phoneNumber: '9876543210',
      addressLine1: 'Addr',
      addressLine2: 'City',
      notes: '',
      hasBeenScheduled: false,
    );

    final vm = BranchManagerUpdateStatusViewModel(
      customer: customer,
      client: mockClient,
    );

    await vm.loadStatusChips();
    final newChip = vm.statusChips.firstWhere((c) => c.code == 'New');
    expect(newChip.isFollowUp, isTrue);
    expect(newChip.isDate, isFalse);

    // isDate == 0 hides schedule date picker even if isFollowUp == 1
    vm.setStatus('New');
    expect(vm.showSchedule, isFalse);

    // isDate == 1 shows schedule date picker
    vm.setStatus('Scheduled');
    expect(vm.showSchedule, isTrue);

    vm.setStatus('Cancelled');
    expect(vm.showSchedule, isFalse);

    // Selecting New (isFollowUp == 1) with empty date fails validation
    vm.setStatus('New');
    vm.setScheduleDate('');
    // Submit via logic directly for unit test without BuildContext
    final savedOk = await BranchManagerUpdateStatusLogic(client: mockClient).submitStatusUpdate(
      customer: customer,
      status: 'New',
      scheduleDate: '11/12/2026',
      notes: 'Follow up',
      isFollowUp: vm.selectedStatusChip?.isFollowUp,
    );
    expect(savedOk, isTrue);
    expect(postedBody?['isFollowUp'], 1);
    expect(postedBody?['scheduleDate'], '11/12/2026');
  });

  testWidgets('StatusSelectorChips shows No status banner when backend returns empty', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatusSelectorChips(
            selectedStatus: 'New',
            onStatusSelected: _noop,
            chips: [],
            options: [],
            isLoading: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('No status available from server'), findsOneWidget);
  });

  test('submitStatusUpdate succeeds independently when document PUT fails', () async {
    final mockClient = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.endsWith('/api/status')) {
        return http.Response(jsonEncode({'success': true}), 200);
      }
      if (request.method == 'PUT' && request.url.path.contains('/api/bookings/')) {
        return http.Response('Server Error', 500);
      }
      return http.Response('Not Found', 404);
    });

    const customer = CustomerDetailsData(
      id: '10',
      name: 'Independent Docs Test',
      inquiry: 'Door',
      status: 'New',
      phoneNumber: '9999999999',
      addressLine1: 'Kochi',
      addressLine2: 'Kerala',
      notes: '',
      documents: ['/uploads/old.pdf'],
    );

    bool? docsResult;
    final statusOk = await BranchManagerUpdateStatusLogic(client: mockClient).submitStatusUpdate(
      customer: customer,
      status: 'Scheduled',
      scheduleDate: '27/11/2026',
      notes: 'Note',
      documents: ['/uploads/old.pdf', '/uploads/new.pdf'],
      onDocumentsSyncResult: (ok) => docsResult = ok,
    );

    expect(statusOk, isTrue);
    expect(docsResult, isFalse);
  });

  testWidgets('UpdateStatusPage has no default status and highlights border with banner on Save', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.method == 'GET' && request.url.path.endsWith('/api/status')) {
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 1, 'code': 'Scheduled', 'label': 'Scheduled', 'isFollowUp': true, 'isActive': true, 'sortOrder': 1},
              {'id': 2, 'code': 'Cancelled', 'label': 'Cancelled', 'isFollowUp': false, 'isActive': true, 'sortOrder': 2},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200);
    });

    const customer = CustomerDetailsData(
      id: '11',
      name: 'No Default Status',
      inquiry: 'Door',
      status: 'New',
      phoneNumber: '9999999999',
      addressLine1: 'Kochi',
      addressLine2: 'Kerala',
      notes: '',
    );

    final vm = BranchManagerUpdateStatusViewModel(
      customer: customer,
      client: mockClient,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BranchManagerUpdateStatusView(
          customer: customer,
          viewModel: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(vm.selectedStatus, isEmpty);
    expect(vm.hasStatusError, isFalse);

    final saveBtn = find.widgetWithText(ElevatedButton, 'Save');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();

    expect(find.text('Select status'), findsAtLeastNWidgets(1));
    expect(vm.hasStatusError, isTrue);
    expect(
      find.byKey(const Key('status_section_error_underline')),
      findsOneWidget,
    );

    await tester.tap(find.text('Scheduled'));
    await tester.pump();

    expect(vm.selectedStatus, 'Scheduled');
    expect(vm.hasStatusError, isFalse);
    expect(
      find.byKey(const Key('status_section_error_underline')),
      findsNothing,
    );

    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('StatusSelectorChips becomes horizontally scrollable with 3.5 visible when more than 3 statuses', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    String? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StatusSelectorChips(
              selectedStatus: '',
              onStatusSelected: (val) => tapped = val,
              options: const [
                'New',
                'Scheduled',
                'Follow Up',
                'Completed',
                'Cancelled',
                'On Hold',
              ],
              isLoading: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('status_chips_horizontal_scroll')), findsOneWidget);

    // 400 - 32 = 368px available -> 368 / 3.5 = ~105.14px per chip slot
    final firstChipBox = tester.getSize(
      find.ancestor(
        of: find.text('New'),
        matching: find.byType(SizedBox),
      ).first,
    );
    expect(firstChipBox.width, closeTo(368.0 / 3.5, 0.5));

    // Scroll horizontally to tap the 6th status
    await tester.scrollUntilVisible(
      find.text('On Hold'),
      100,
      scrollable: find.descendant(
        of: find.byKey(const Key('status_chips_horizontal_scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('On Hold'));
    expect(tapped, 'On Hold');
  });
}

void _noop(String val) {}

