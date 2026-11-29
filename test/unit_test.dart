import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:granthalay/core/constants/app_constants.dart';
import 'package:granthalay/models/book.dart';
import 'package:granthalay/models/borrow_record.dart';
import 'package:granthalay/services/api_service.dart';
import 'package:granthalay/services/auth_session.dart';
import 'package:granthalay/repositories/book_repository.dart';
import 'package:granthalay/repositories/member_repository.dart';
import 'package:granthalay/repositories/borrowing_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiService Render Configuration Tests', () {
    test('Default API base URL points to Render backend', () {
      expect(
        AppConstants.defaultApiBaseUrl,
        'https://granthalay-backend-oqgs.onrender.com/api',
      );
      expect(
        AppConstants.renderUrl,
        'https://granthalay-backend-oqgs.onrender.com/api',
      );
    });

    test('Migrates saved legacy Railway URL to Render backend URL', () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyApiBaseUrl:
            'https://practical-kindness-production-f75a.up.railway.app/api',
      });

      final apiService = ApiService();
      await apiService.ensureInitialized();

      expect(
        apiService.baseUrl,
        'https://granthalay-backend-oqgs.onrender.com/api',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(AppConstants.keyApiBaseUrl),
        'https://granthalay-backend-oqgs.onrender.com/api',
      );
    });
  });

  group('Granthalay Repository & Demo State Tests', () {
    late ApiService apiService;
    late BookRepositoryImpl bookRepo;
    late MemberRepositoryImpl memberRepo;
    late BorrowingRepositoryImpl borrowingRepo;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      apiService = ApiService(isDemoMode: true);
      bookRepo = BookRepositoryImpl(apiService);
      memberRepo = MemberRepositoryImpl(apiService);
      borrowingRepo = BorrowingRepositoryImpl(apiService, bookRepo, memberRepo);
    });

    test('Initial books are loaded with Marathi and English titles', () async {
      final books = await bookRepo.getBooks();
      expect(books.isNotEmpty, isTrue);
      expect(books.any((b) => b.titleMr == 'मृत्युंजय'), isTrue);
    });

    test('Searching members matches both Marathi and English names', () async {
      final marathiResults = await memberRepo.searchMembers('राहुल');
      expect(marathiResults.length, 1);
      expect(marathiResults.first.memberCode, 'M001');

      final englishResults = await memberRepo.searchMembers('Rahul');
      expect(englishResults.length, 1);
      expect(englishResults.first.memberCode, 'M001');

      final codeResults = await memberRepo.searchMembers('M001');
      expect(codeResults.length, 1);
    });

    test('Issuing a book creates a record and decreases available copies', () async {
      final books = await bookRepo.getBooks();
      final targetBook = books.firstWhere((b) => b.availableCopies > 0);
      final initialAvail = targetBook.availableCopies;

      final members = await memberRepo.getMembers();
      final member = members.first;

      final newRecord = BorrowRecord(
        id: '',
        bookId: targetBook.id,
        bookCode: targetBook.bookCode,
        bookTitleMr: targetBook.titleMr,
        bookTitleEn: targetBook.titleEn,
        memberId: member.id,
        memberCode: member.memberCode,
        memberNameMr: member.nameMr,
        memberNameEn: member.nameEn,
        issueDate: DateTime.now(),
        dueDate: DateTime.now().add(const Duration(days: 14)),
        status: BorrowStatus.issued,
      );

      final issued = await borrowingRepo.issueBook(newRecord);
      expect(issued.id.isNotEmpty, isTrue);

      final updatedBook = await bookRepo.getBookById(targetBook.id);
      expect(updatedBook?.availableCopies, initialAvail - 1);
    });

    test('Returning a book marks it as returned and restores available copies', () async {
      final activeRecords = await borrowingRepo.getIssuedRecords();
      expect(activeRecords.isNotEmpty, isTrue);

      final recordToReturn = activeRecords.first;
      final bookBefore = await bookRepo.getBookById(recordToReturn.bookId);
      final initialAvail = bookBefore?.availableCopies ?? 0;

      final returned = await borrowingRepo.returnBook(recordToReturn.id);
      expect(returned.isReturned, isTrue);
      expect(returned.returnDate, isNotNull);

      final bookAfter = await bookRepo.getBookById(recordToReturn.bookId);
      expect(bookAfter?.availableCopies, initialAvail + 1);
    });

    test('Dashboard statistics are calculated dynamically', () async {
      final stats = await borrowingRepo.getDashboardStats();
      expect(stats.totalBooks, greaterThan(0));
      expect(stats.totalMembers, greaterThan(0));
      expect(stats.totalCopies, greaterThanOrEqualTo(stats.availableCopies));
    });

    test('Book search matches name, index/bookCode, and ISBN variants', () {
      const book = Book(
        id: '14',
        bookCode: '10',
        titleMr: 'अतिशय क्षेत्र सावरगाव',
        titleEn: 'Atishay Kshetra Sawargaon',
        authorMr: 'शिवाजी सावंत',
        authorEn: 'Shivaji Sawant',
        category: 'इतिहास (History)',
        isbn: '978-81-7766-321-1',
        totalCopies: 3,
        availableCopies: 3,
      );

      expect(book.matchesSearch('सावरगाव'), isTrue);
      expect(book.matchesSearch('Sawargaon'), isTrue);
      expect(book.matchesSearch('10'), isTrue);
      expect(book.matchesSearch('#10'), isTrue);
      expect(book.matchesSearch('978-81-7766-321-1'), isTrue);
      expect(book.matchesSearch('9788177663211'), isTrue);
      expect(book.matchesSearch('#978-81-7766-321-1'), isTrue);
      expect(book.matchesSearch('#'), isFalse);
      expect(book.matchesSearch('99999'), isFalse);
    });

    test('Borrow records are enriched with book ISBN and match ISBN search', () async {
      final records = await borrowingRepo.getAllRecords();
      final bk001Record = records.firstWhere((r) => r.bookCode == 'BK-001');

      expect(bk001Record.bookIsbn, '978-81-7766-321-1');
      expect(bk001Record.matchesSearch('978-81-7766-321-1'), isTrue);
      expect(bk001Record.matchesSearch('9788177663211'), isTrue);
      expect(bk001Record.matchesSearch('#978-81-7766-321-1'), isTrue);
      expect(bk001Record.matchesSearch('BK-001'), isTrue);
      expect(bk001Record.matchesSearch('000-00-0000'), isFalse);
    });
  });

  group('AuthSession Persistence Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Saves and clears login session in SharedPreferences', () async {
      expect(await AuthSession.isLoggedIn(), isFalse);

      await AuthSession.saveLogin('admin');
      expect(await AuthSession.isLoggedIn(), isTrue);

      await AuthSession.clearSession();
      expect(await AuthSession.isLoggedIn(), isFalse);
    });
  });

  group('Live Mode Dashboard Statistics Reconciliation Tests', () {
    test('Uses actual empty borrow_books records (0) when backend statistics reports stale issuedBooks', () async {
      SharedPreferences.setMockInitialValues({'is_demo_mode': false});
      final liveApi = _FakeLiveApiService();
      final bookRepo = BookRepositoryImpl(liveApi);
      final memberRepo = MemberRepositoryImpl(liveApi);
      final borrowingRepo = BorrowingRepositoryImpl(liveApi, bookRepo, memberRepo);

      final stats = await borrowingRepo.getDashboardStats();

      expect(stats.totalBooks, 1117);
      expect(stats.availableCopies, 5085);
      expect(stats.issuedBooks, 0);
      expect(stats.overdueBooks, 0);
      expect(stats.totalReturned, 0);
    });
  });
}

class _FakeLiveApiService extends ApiService {
  _FakeLiveApiService() : super(isDemoMode: false);

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParams}) async {
    if (path == '/dashboard/statistics') {
      return {
        'totalBooks': 1117,
        'totalCopies': 5089,
        'availableCopies': 5085,
        'issuedBooks': 4,
        'totalMembers': 0,
        'overdueBooks': 0,
        'totalReturned': 0,
      };
    }
    if (path.startsWith('/borrow-records')) {
      return {'content': <dynamic>[], 'totalElements': 0};
    }
    if (path.startsWith('/books') || path.startsWith('/members')) {
      return <dynamic>[];
    }
    return <dynamic>[];
  }
}
