import '../../core/store.dart';
import '../../ui/kit.dart';
import 'courier_home.dart';
import 'dispatch/dispatch_desk.dart';
import 'parts/courier_page.dart';

/// The side of the people who deliver: a courier on the road, or the desk of
/// a partner company.
class CourierApp extends StatefulWidget {
  const CourierApp({super.key});

  @override
  State<CourierApp> createState() => _CourierAppState();
}

class _CourierAppState extends State<CourierApp> {
  (String, String?)? _who;

  @override
  void initState() {
    super.initState();
    GryffScope.read(context)
      ..fillDays()
      ..parkCouriers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = GryffScope.of(context);
    final who = (store.meId, store.dispatcherFor);
    if (_who != null && _who != who) closePages(context);
    _who = who;
  }

  @override
  Widget build(BuildContext context) {
    final store = GryffScope.of(context);
    final company = store.partner(store.dispatcherFor);
    return company == null
        ? CourierHome(key: ValueKey(store.meId))
        : DispatchDesk(key: ValueKey(company.id), company: company);
  }
}
