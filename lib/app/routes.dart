import 'package:flutter/material.dart';

import '../features/01_auth/view/account_profile_view.dart';
import '../features/01_auth/view/settings_view.dart';
import '../features/02_transactions/data/transaction_model.dart';
import '../features/02_transactions/view/transaction_form_view.dart';
import '../features/03_budgets/data/budget_model.dart';
import '../features/03_budgets/view/budget_form_view.dart';

/// Definisi rute navigasi bernama di aplikasi.
abstract final class AppRoutes {
  static const String home = '/';
  static const String transactionForm = '/transactions/form';
  static const String budgetForm = '/budgets/form';
  static const String accountProfile = '/account/profile';
  static const String settings = '/settings';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case transactionForm:
        final tx = settings.arguments as TransactionModel?;
        return MaterialPageRoute(
          builder: (_) => TransactionFormView(existingTransaction: tx),
        );
      case budgetForm:
        final budget = settings.arguments as BudgetProgressModel?;
        return MaterialPageRoute(
          builder: (_) => BudgetFormView(existingBudget: budget),
        );
      case accountProfile:
        return MaterialPageRoute(builder: (_) => const AccountProfileView());
      case AppRoutes.settings:
        return MaterialPageRoute(builder: (_) => const SettingsView());
      default:
        return null;
    }
  }
}
