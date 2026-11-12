import 'package:anybooking/core/error/app_exception.dart';
import 'package:anybooking/features/shop/data/service_repository.dart';
import 'package:anybooking/features/shop/domain/service.dart';

/// 測試用：在記憶體中保存服務項目。
class FakeServiceRepository implements ServiceRepository {
  FakeServiceRepository([List<Service>? services]) : services = [...?services];

  List<Service> services;
  AppException? nextError;
  final calls = <String>[];
  var _nextId = 1;

  void _throwIfNeeded() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<List<Service>> fetchAll(String shopId) async {
    calls.add('fetchAll');
    _throwIfNeeded();
    return [...services]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }

  @override
  Future<Service> create(
    String shopId,
    ServiceDraft draft, {
    required int sortOrder,
  }) async {
    calls.add('create:${draft.name.trim()}:$sortOrder');
    _throwIfNeeded();
    final created = Service(
      id: 'new-${_nextId++}',
      shopId: shopId,
      name: draft.name.trim(),
      description: draft.trimmedDescription,
      durationMinutes: draft.durationMinutes,
      price: draft.price,
      isActive: draft.isActive,
      sortOrder: sortOrder,
    );
    services.add(created);
    return created;
  }

  @override
  Future<Service> update(ServiceDraft draft) async {
    calls.add('update:${draft.id}');
    _throwIfNeeded();
    final index = services.indexWhere((s) => s.id == draft.id);
    final updated = services[index].copyWith(
      name: draft.name.trim(),
      description: draft.trimmedDescription,
      durationMinutes: draft.durationMinutes,
      price: draft.price,
      isActive: draft.isActive,
    );
    services[index] = updated;
    return updated;
  }

  @override
  Future<void> delete(String serviceId) async {
    calls.add('delete:$serviceId');
    _throwIfNeeded();
    services.removeWhere((s) => s.id == serviceId);
  }

  @override
  Future<void> reorder(List<String> serviceIds) async {
    calls.add('reorder:${serviceIds.join(',')}');
    _throwIfNeeded();
    services = [
      for (var i = 0; i < serviceIds.length; i++)
        services
            .firstWhere((s) => s.id == serviceIds[i])
            .copyWith(sortOrder: i + 1),
    ];
  }
}

Service testService(String id, {int sortOrder = 1, bool active = true}) =>
    Service(
      id: id,
      shopId: 'shop-1',
      name: '服務$id',
      durationMinutes: 60,
      price: 500,
      isActive: active,
      sortOrder: sortOrder,
    );
