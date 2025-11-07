import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../widgets/admin_scaffold.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      title: AppLocalizations.of(context).t('support'),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).t('support_heading'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(context).t('support_description')),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.email),
              title: Text(AppLocalizations.of(context).t('support_email')),
              subtitle: Text('support@example.com'),
            ),
            ListTile(
              leading: const Icon(Icons.phone),
              title: Text(AppLocalizations.of(context).t('support_phone')),
              subtitle: Text('+1 555 123 4567'),
            ),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(context).t('support_faq_heading'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ExpansionTile(
              title: Text(AppLocalizations.of(context).t('support_faq_q1')),
              children: [Padding(padding: const EdgeInsets.all(12.0), child: Text(AppLocalizations.of(context).t('support_faq_a1')))],
            ),
            ExpansionTile(
              title: Text(AppLocalizations.of(context).t('support_faq_q2')),
              children: [Padding(padding: const EdgeInsets.all(12.0), child: Text(AppLocalizations.of(context).t('support_faq_a2')))],
            ),
          ],
        ),
      ),
    );
  }
}
