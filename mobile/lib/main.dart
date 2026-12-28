import 'package:material_ui/material_ui.dart';

void main() => runApp(const FinAdvisorApp());

class FinAdvisorApp extends StatelessWidget {
  const FinAdvisorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinAdvisor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff285a46),
          surface: const Color(0xfff8faf8),
        ),
        useMaterial3: true,
      ),
      home: const DemoHome(),
    );
  }
}

class DemoHome extends StatefulWidget {
  const DemoHome({super.key});

  @override
  State<DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends State<DemoHome> {
  int selectedPage = 0;

  @override
  Widget build(BuildContext context) {
    const pages = [OverviewPage(), ActivityPage(), PlanPage(), ProfilePage()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('finadvisor'),
        actions: const [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('DEMO MODE')),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xffe6f0e5),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: const Text(
              'Fictional data only. This is not a secure app.',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(child: pages[selectedPage]),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedPage,
        onDestinationSelected: (index) => setState(() => selectedPage = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.track_changes_outlined),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class OverviewPage extends StatelessWidget {
  const OverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('YOUR FINANCIAL OVERVIEW', style: theme.textTheme.labelSmall),
        const SizedBox(height: 8),
        Text('Good morning, Alex', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text('A little clarity for your money, every day.'),
        const SizedBox(height: 24),
        Card(
          color: const Color(0xff285a46),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total spent this month',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '₹28,450.00',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Illustrative demo total',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Recent transactions', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        const TransactionCard(),
        const SizedBox(height: 16),
        const Text(
          'Charts, import, editing, and financial calculations are not '
          'implemented in this mobile demo.',
        ),
      ],
    );
  }
}

class TransactionCard extends StatelessWidget {
  const TransactionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.local_cafe_outlined),
            title: Text('The Coffee House'),
            subtitle: Text('Food & dining · Want'),
            trailing: Text('− ₹420.00'),
          ),
          ListTile(
            leading: Icon(Icons.shopping_basket_outlined),
            title: Text('Fresh Basket'),
            subtitle: Text('Groceries · Need'),
            trailing: Text('− ₹1,840.00'),
          ),
        ],
      ),
    );
  }
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your transactions',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text('Fictional activity for design review.'),
        const SizedBox(height: 16),
        const TransactionCard(),
      ],
    );
  }
}

class PlanPage extends StatelessWidget {
  const PlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your spending plan',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        const Text(
          'Budgets and personalized insights are not implemented yet.',
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Your profile', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        const Text(
          'Profile registration, editing, deletion, and device authentication '
          'are not implemented in the mobile demo. Do not enter real data.',
        ),
        const SizedBox(height: 16),
        const Card(
          child: ListTile(
            leading: Icon(Icons.person_outline),
            title: Text('Demo profile'),
            subtitle: Text('Fictional and unverified'),
          ),
        ),
      ],
    );
  }
}
