import 'package:flutter/foundation.dart';
import '../models/borrow_record.dart';
import '../models/dashboard_stats.dart';
import '../services/api_service.dart';
import '../repositories/book_repository.dart';
import '../repositories/member_repository.dart';
import '../data/demo_data.dart';

abstract class BorrowingRepository {
  List<BorrowRecord> get records;
  Future<List<BorrowRecord>> getAllRecords();
  Future<List<BorrowRecord>> getIssuedRecords();
  Future<List<BorrowRecord>> getOverdueRecords();
  Future<List<BorrowRecord>> getMemberBorrowHistory(String memberId);
  Future<BorrowRecord> issueBook(BorrowRecord record);
  Future<BorrowRecord> returnBook(String recordId);
  Future<DashboardStats> getDashboardStats();
}

class BorrowingRepositoryImpl extends ChangeNotifier implements BorrowingRepository {
  final ApiService _apiService;
  final BookRepository _bookRepository;
  final MemberRepository _memberRepository;

  List<BorrowRecord> _records = [];
  bool _isLoading = false;
  String? _errorMessage;
  Future<List<BorrowRecord>>? _inFlightGetAllRecords;

  @override
  List<BorrowRecord> get records => List.unmodifiable(_records);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  BorrowingRepositoryImpl(
    this._apiService,
    this._bookRepository,
    this._memberRepository,
  ) {
    if (_apiService.isDemoMode) {
      _initDemoData();
    } else {
      _records = [];
      getAllRecords();
    }
    _apiService.addListener(_onApiServiceChanged);
  }

  void _onApiServiceChanged() {
    if (_apiService.isDemoMode) {
      _initDemoData();
      notifyListeners();
    } else {
      _records = [];
      getAllRecords();
    }
  }

  @override
  void dispose() {
    _apiService.removeListener(_onApiServiceChanged);
    super.dispose();
  }

  void _initDemoData() {
    _records = DemoData.getInitialBorrowRecords();
  }

  @override
  Future<List<BorrowRecord>> getAllRecords() async {
    if (_apiService.isDemoMode) {
      return _records;
    }

    return _inFlightGetAllRecords ??= _fetchAllRecords().whenComplete(() {
      _inFlightGetAllRecords = null;
    });
  }

  Future<List<BorrowRecord>> _fetchAllRecords() async {
    _isLoading = true;
    _errorMessage = null;

    try {
      final response = await _apiService.get('/borrow-records');
      List<dynamic> items = [];
      if (response is List) {
        items = response;
      } else if (response is Map && response['content'] is List) {
        items = response['content'] as List<dynamic>;
      }
      _records = items.map((item) => BorrowRecord.fromJson(item as Map<String, dynamic>)).toList();
      notifyListeners();
      return _records;
    } catch (e) {
      _errorMessage = e.toString();
      return _records;
    } finally {
      _isLoading = false;
    }
  }

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;
    if (response is Map && response['content'] is List) {
      return response['content'] as List<dynamic>;
    }
    return [];
  }

  @override
  Future<List<BorrowRecord>> getIssuedRecords() async {
    if (_apiService.isDemoMode) {
      return _records.where((r) => !r.isReturned).toList();
    } else {
      try {
        final response = await _apiService.get('/borrow-records/issued');
        final items = _extractList(response);
        if (items.isNotEmpty) {
          return items.map((item) => BorrowRecord.fromJson(item as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
      return _records.where((r) => !r.isReturned).toList();
    }
  }

  @override
  Future<List<BorrowRecord>> getOverdueRecords() async {
    if (_apiService.isDemoMode) {
      return _records.where((r) => r.isCurrentlyOverdue).toList();
    } else {
      try {
        final response = await _apiService.get('/borrow-records/overdue');
        final items = _extractList(response);
        if (items.isNotEmpty) {
          return items.map((item) => BorrowRecord.fromJson(item as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
      return _records.where((r) => r.isCurrentlyOverdue).toList();
    }
  }

  @override
  Future<List<BorrowRecord>> getMemberBorrowHistory(String memberId) async {
    if (_apiService.isDemoMode) {
      return _records.where((r) => r.memberId == memberId).toList();
    } else {
      try {
        final response = await _apiService.get('/members/$memberId/borrow-history');
        final items = _extractList(response);
        if (items.isNotEmpty) {
          return items.map((item) => BorrowRecord.fromJson(item as Map<String, dynamic>)).toList();
        }
      } catch (_) {}
      return _records.where((r) => r.memberId == memberId).toList();
    }
  }

  @override
  Future<BorrowRecord> issueBook(BorrowRecord record) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_apiService.isDemoMode) {
        // Decrease copy count in demo state
        await _bookRepository.updateCopies(record.bookId, -1);

        final newId = (DateTime.now().millisecondsSinceEpoch % 100000).toString();
        final createdRecord = record.copyWith(
          id: record.id.isEmpty ? newId : record.id,
          status: BorrowStatus.issued,
        );
        _records.insert(0, createdRecord);
        _isLoading = false;
        notifyListeners();
        return createdRecord;
      } else {
        // Post to Spring Boot /api/borrow-records/issue
        final payload = {
          'bookId': int.tryParse(record.bookId) ?? 0,
          'memberId': int.tryParse(record.memberId) ?? 0,
          'issueDate': record.issueDate.toIso8601String().split('T')[0],
          'dueDate': record.dueDate.toIso8601String().split('T')[0],
        };
        final response = await _apiService.post('/borrow-records/issue', payload);
        final createdRecord = BorrowRecord.fromJson(response as Map<String, dynamic>);
        _records.insert(0, createdRecord);
        await _bookRepository.updateCopies(record.bookId, -1);
        _isLoading = false;
        notifyListeners();
        return createdRecord;
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  @override
  Future<BorrowRecord> returnBook(String recordId) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_apiService.isDemoMode) {
        final index = _records.indexWhere((r) => r.id == recordId);
        if (index == -1) {
          throw Exception('Record not found');
        }
        final existing = _records[index];
        if (existing.isReturned) {
          throw Exception('Already returned');
        }

        final updated = existing.copyWith(
          returnDate: DateTime.now(),
          status: BorrowStatus.returned,
        );
        _records[index] = updated;

        // Increase copy count in demo state
        await _bookRepository.updateCopies(existing.bookId, 1);

        _isLoading = false;
        notifyListeners();
        return updated;
      } else {
        // Post to Spring Boot /api/borrow-records/{id}/return
        final response = await _apiService.post('/borrow-records/$recordId/return', {});
        final updated = BorrowRecord.fromJson(response as Map<String, dynamic>);
        final index = _records.indexWhere((r) => r.id == recordId);
        if (index != -1) {
          _records[index] = updated;
          await _bookRepository.updateCopies(updated.bookId, 1);
        } else {
          _records.insert(0, updated);
          await _bookRepository.updateCopies(updated.bookId, 1);
        }
        _isLoading = false;
        notifyListeners();
        return updated;
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  @override
  Future<DashboardStats> getDashboardStats() async {
    if (_apiService.isDemoMode) {
      final books = _bookRepository.books;
      final members = _memberRepository.members;

      int totalCopies = 0;
      int availableCopies = 0;
      final categoryMap = <String, int>{};

      for (var b in books) {
        totalCopies += b.totalCopies;
        availableCopies += b.availableCopies;
        categoryMap[b.category] = (categoryMap[b.category] ?? 0) + 1;
      }

      int activeIssued = 0;
      int overdue = 0;
      int returned = 0;

      for (var r in _records) {
        if (r.isReturned) {
          returned++;
        } else {
          activeIssued++;
          if (r.isCurrentlyOverdue) {
            overdue++;
          }
        }
      }

      return DashboardStats(
        totalBooks: books.length,
        totalCopies: totalCopies,
        availableCopies: availableCopies,
        issuedBooks: activeIssued,
        totalMembers: members.length,
        overdueBooks: overdue,
        totalReturned: returned,
        categoryDistribution: categoryMap,
      );
    } else {
      int localOverdue = 0;
      int localIssued = 0;
      int localReturned = 0;
      for (var r in _records) {
        if (r.isReturned) {
          localReturned++;
        } else {
          localIssued++;
          if (r.isCurrentlyOverdue) {
            localOverdue++;
          }
        }
      }

      DashboardStats? stats;
      try {
        final response = await _apiService.get('/dashboard/statistics');
        if (response != null && response is Map<String, dynamic>) {
          stats = DashboardStats.fromJson(response);
        }
      } catch (_) {
        try {
          final response = await _apiService.get('/dashboard/stats');
          if (response != null && response is Map<String, dynamic>) {
            stats = DashboardStats.fromJson(response);
          }
        } catch (_) {}
      }

      if (stats != null) {
        final effectiveOverdue = stats.overdueBooks > localOverdue ? stats.overdueBooks : localOverdue;
        final effectiveIssued = stats.issuedBooks > localIssued ? stats.issuedBooks : localIssued;
        final effectiveReturned = stats.totalReturned > localReturned ? stats.totalReturned : localReturned;
        return stats.copyWith(
          overdueBooks: effectiveOverdue,
          issuedBooks: effectiveIssued,
          totalReturned: effectiveReturned,
        );
      }

      // Fallback: calculate stats from loaded book, member, and record lists
      final books = _bookRepository.books;
      final members = _memberRepository.members;
      if (books.isNotEmpty || members.isNotEmpty || _records.isNotEmpty) {
        int totalCopies = 0;
        int availableCopies = 0;
        for (var b in books) {
          totalCopies += b.totalCopies;
          availableCopies += b.availableCopies;
        }
        return DashboardStats(
          totalBooks: books.length,
          totalCopies: totalCopies > 0 ? totalCopies : books.length,
          availableCopies: availableCopies,
          issuedBooks: localIssued > 0 ? localIssued : ((totalCopies - availableCopies) > 0 ? (totalCopies - availableCopies) : 0),
          totalMembers: members.length,
          overdueBooks: localOverdue,
          totalReturned: localReturned,
        );
      }
      return DashboardStats.empty();
    }
  }
}
