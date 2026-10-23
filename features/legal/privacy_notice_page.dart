import 'package:flutter/material.dart';

class PrivacyNoticePage extends StatelessWidget {
  const PrivacyNoticePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy Notice and Terms of Use'),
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
                'Privacy Notice and Terms of Use',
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
              const SizedBox(height: 28),
              Text(
                'Terms of Use',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '1. Acceptance of Terms',
                'By creating an account, downloading, accessing, or using the Corn Leaf Disease Classifier application (the "Application"), you agree to be bound by these Terms and Conditions. If you do not agree with any part of these terms, you must not use the Application. Your use of the Application constitutes your acceptance of these terms in their entirety.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '2. Purpose of the Application',
                'The Application is designed to assist users in identifying possible corn leaf diseases through image-based analysis using machine learning technology. The Application analyzes images of corn leaves submitted by users and provides classifications based on trained models.\n\nThe Application is intended as a decision-support tool to provide preliminary analysis and recommendations. It is not a substitute for professional agricultural consultation or diagnosis.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '3. No Professional Agricultural Advice',
                'The Application does not provide professional agricultural advice. Disease identifications and recommendations generated by the Application are based on image analysis and machine learning models and should not be considered professional agricultural diagnosis or treatment recommendations.\n\nThe Application does not replace advice from licensed agriculturists, crop specialists, extension officers, or government agricultural offices. For significant crop management decisions, disease treatment, or agricultural concerns, users must seek professional assistance from qualified agricultural professionals or contact your local Department of Agriculture office.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '4. User Responsibilities',
                'By using this Application, you agree to:\n\n• Provide accurate, complete, and truthful information during account registration\n• Keep your login credentials confidential and secure\n• Not share your account with others or allow unauthorized access\n• Upload only images of corn leaves that you own or are authorized to use\n• Use the Application lawfully and in accordance with these Terms and Conditions\n• Not use the Application for any unlawful or prohibited purposes\n• Not attempt to interfere with the Application\'s operation or functionality\n• Accept responsibility for all activities under your account\n\nYou are solely responsible for maintaining the confidentiality of your password and for all activities that occur under your account.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '5. Prohibited Activities',
                'You agree not to engage in any of the following activities:\n\n• Upload or share unlawful, offensive, defamatory, or obscene content\n• Upload images that do not relate to the Application\'s intended purpose\n• Attempt unauthorized access to the Application or its systems\n• Use automated tools, bots, or scrapers to interact with the Application\n• Reverse engineer, decompile, disassemble, or attempt to derive the source code of the Application\n• Tamper with, modify, or interfere with the Application\'s operation\n• Use the Application for fraudulent, deceptive, or malicious purposes\n• Harass, threaten, or abuse other users\n• Attempt to circumvent security measures\n• Distribute malware or harmful code\n\nAny violation of these prohibitions may result in account suspension or termination and potential legal action.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '6. Intellectual Property',
                'The Application\'s software, design, documentation, logos, interface, graphics, artwork, and content are protected by applicable intellectual property laws, including copyright and trademark laws. All rights are reserved.\n\nYou may not copy, modify, distribute, sell, transfer, or reproduce the Application or any part of it without prior written permission from the developers. You receive a limited, non-exclusive license to use the Application only as intended and in accordance with these Terms and Conditions.\n\nUser-uploaded images remain your property, but by uploading them, you grant the Application permission to use the images for disease analysis and Application improvement purposes.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '7. Limitation of Liability',
                'Disease detection results generated by the Application are based on the submitted image and the system\'s analytical capabilities. Results should be considered informational only and should not be the sole basis for agricultural decisions or crop management actions.\n\nThe developers, creators, and operators of the Application are not responsible for:\n\n• Crop losses, yield reductions, or agricultural failures\n• Financial losses or reduced profitability\n• Damages to crops, farm equipment, or property\n• Other indirect, consequential, or incidental damages\n\nThat result from reliance solely on the Application\'s disease detection results. Users assume all responsibility and risk for agricultural decisions made based on the Application\'s output.\n\nThe Application is provided "as is" without warranties of any kind, express or implied, including fitness for a particular purpose or accuracy of results.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '8. Availability of Service',
                'The Application may occasionally undergo maintenance, updates, patches, or experience interruptions due to technical issues, server problems, or circumstances beyond the developers\' control. Continuous, uninterrupted availability of the Application is not guaranteed.\n\nWe will make reasonable efforts to minimize service disruptions and will notify users of planned maintenance when possible. We are not liable for service interruptions, unavailability, or data loss resulting from maintenance or technical issues.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '9. Account Suspension or Termination',
                'We reserve the right to suspend or terminate your account if:\n\n• You violate these Terms and Conditions\n• You engage in prohibited activities or misuse of the Application\n• You violate applicable laws or regulations\n• We have reasonable grounds to believe you are using the Application fraudulently or for unlawful purposes\n• You remain inactive for an extended period\n\nAccount termination may result in permanent loss of access to your account and associated data. We may also pursue legal action for serious violations.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '10. Amendments',
                'These Terms and Conditions may be updated, revised, or amended from time to time at the discretion of the developers. When material changes are made, we will notify you through:\n\n• A notice displayed within the Application\n• An email notification to your registered email address\n• A prominent notification before changes take effect\n\nYour continued use of the Application following notification of changes constitutes your acceptance of the revised Terms and Conditions. We encourage you to review these terms periodically to remain informed of any modifications.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '11. Governing Law and Jurisdiction',
                'These Terms and Conditions are governed by and construed in accordance with the laws of the Republic of the Philippines. Any legal proceedings, disputes, or claims arising out of or related to the Application or these Terms and Conditions shall be subject to the jurisdiction of the appropriate courts of the Philippines.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '12. Disclaimer',
                'Your use of the Application is at your own risk. The Application is provided on an "as-is" basis without any warranties, representations, or guarantees of any kind. The developers make no warranty that:\n\n• The Application will meet your requirements\n• The Application will be error-free or uninterrupted\n• Disease detection results will be accurate or reliable\n• Any defects will be corrected\n• The Application is free from harmful components\n\nYou assume all responsibility for results obtained and conclusions drawn from the use of the Application.',
              ),
              const SizedBox(height: 12),
              _buildSection(
                context,
                '13. Entire Agreement',
                'These Terms and Conditions, together with the Privacy Notice, constitute the entire agreement between you and the developers regarding your use of the Application. These terms supersede any prior understandings or agreements. If any provision of these Terms and Conditions is found to be invalid or unenforceable, the remaining provisions shall continue in full force and effect.',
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
