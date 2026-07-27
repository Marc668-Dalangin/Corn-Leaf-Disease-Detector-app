import 'package:flutter/material.dart';

class PrivacyNoticePage extends StatelessWidget {
  const PrivacyNoticePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Notice'),
        backgroundColor: const Color(0xFF2F7F39),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Privacy Notice',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              _buildSection(
                context,
                '1. Introduction',
                'This Privacy Notice describes how the Corn Leaf Disease Classifier application (the "Application") collects, uses, stores, and protects your personal information. We are committed to protecting your privacy and ensuring you have a positive experience on our platform.\n\nThe Application follows the principles established under Republic Act No. 10173 (Data Privacy Act of 2012) and applicable issuances of the National Privacy Commission. We respect your right to personal data protection and are transparent about our data practices.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '2. Information Collected',
                'The Application may collect the following categories of personal information:\n\n• Email address - used for account creation and authentication\n• Username - used for account identification\n• Disease detection history - records of your disease classification requests\n• Date and time of detections - timestamps of when you performed analyses\n• Uploaded corn leaf images - only for the purpose of disease analysis within the Application\n\nWe do not collect unnecessary personal information beyond what is required for the functionality of the Application. We do not collect sensitive personal information such as health conditions, family relationships, or financial information.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '3. Purpose of Collection',
                'Your personal information is collected and used exclusively for the following purposes:\n\n• User authentication and account management\n• Providing accurate disease detection analysis based on submitted images\n• Maintaining your detection history across sessions\n• Synchronizing your history across multiple devices when you use the same account\n• Improving the reliability and functionality of the Application\n• Providing customer support when needed\n\nWe do not collect or use your information for advertising, marketing, or selling to third parties.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '4. Storage of Information',
                'Your personal information may be stored in the following locations:\n\n• Locally on your device - for offline functionality and user convenience\n• Firebase Authentication - for secure account authentication and management\n• Cloud Firestore - for cloud synchronization of your detection history\n\nOnly necessary information is synchronized to the cloud to maintain functionality. Your uploaded detection images are stored temporarily for analysis but are not permanently stored as part of your detection history unless a specific feature requires such storage. You retain control over your data and can request deletion at any time.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '5. Data Security',
                'We implement reasonable administrative, organizational, and technical safeguards designed to help protect your personal information against unauthorized access, alteration, disclosure, or loss. These safeguards include:\n\n• Secure transmission of data using industry-standard encryption protocols\n• Restricted access to personal information by authorized personnel only\n• Regular security assessments and updates\n• Secure authentication mechanisms for your account\n\nHowever, no system is absolutely secure. We cannot guarantee absolute security of your information, and you use the Application at your own risk. We encourage you to use strong passwords and protect your account credentials.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '6. Sharing of Information',
                'Your personal information is not sold, rented, or shared with third parties for commercial purposes. We will only share your information:\n\n• When required by applicable law or valid legal process\n• When required by lawful government authority or court orders\n• With service providers who assist us in operating the Application, subject to strict confidentiality agreements\n• With your explicit consent for specific purposes\n\nWe do not engage in data brokerage or share your information with unrelated third parties.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '7. User Rights',
                'Under the Data Privacy Act of 2012, you have the following rights regarding your personal information:\n\n• Right to be informed about the collection and processing of your personal data\n• Right to access your personal information held by the Application\n• Right to request correction of inaccurate or incomplete personal information\n• Right to deletion of your account and associated records, subject to applicable legal or operational requirements\n• Right to withdraw your consent for data processing where applicable\n• Right to lodge a complaint with the National Privacy Commission regarding data protection\n\nTo exercise these rights, please contact us through the Application\'s support channels.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '8. Data Retention',
                'We retain your personal information only as long as necessary for:\n\n• The operation and functionality of the Application\n• Maintaining your account and detection history\n• Complying with applicable legal or regulatory requirements\n\nYou may request deletion of your account and associated records at any time. Upon deletion, your personal information will be removed from our active systems within a reasonable timeframe, except where longer retention is required by law or necessary for system administration.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '9. Changes to this Privacy Notice',
                'We may update this Privacy Notice from time to time to reflect changes in our practices, technology, legal requirements, or other factors. When we make material changes to this Privacy Notice, we will notify you through:\n\n• A notice displayed within the Application\n• An email notification to your registered email address\n• A prominent notification in the Application before significant changes take effect\n\nYour continued use of the Application following such notifications constitutes your acceptance of the updated Privacy Notice. We encourage you to review this Privacy Notice periodically to stay informed about how we protect your information.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '10. Contact Information',
                'If you have questions about this Privacy Notice, wish to exercise your rights, or have concerns about our data handling practices, please contact us through the support channels provided in the Application. We are committed to addressing your concerns promptly and in accordance with applicable data protection laws.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, String body) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(height: 1.6, fontSize: 14)),
        ],
      ),
    );
  }
}
