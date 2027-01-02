import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'ispect_localizations_ar.dart';
import 'ispect_localizations_ckb.dart';
import 'ispect_localizations_de.dart';
import 'ispect_localizations_en.dart';
import 'ispect_localizations_es.dart';
import 'ispect_localizations_fr.dart';
import 'ispect_localizations_hi.dart';
import 'ispect_localizations_ja.dart';
import 'ispect_localizations_kk.dart';
import 'ispect_localizations_ko.dart';
import 'ispect_localizations_ku.dart';
import 'ispect_localizations_pt.dart';
import 'ispect_localizations_ru.dart';
import 'ispect_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ISpectGeneratedLocalization
/// returned by `ISpectGeneratedLocalization.of(context)`.
///
/// Applications need to include `ISpectGeneratedLocalization.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/ispect_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ISpectGeneratedLocalization.localizationsDelegates,
///   supportedLocales: ISpectGeneratedLocalization.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the ISpectGeneratedLocalization.supportedLocales
/// property.
abstract class ISpectGeneratedLocalization {
  ISpectGeneratedLocalization(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ISpectGeneratedLocalization? of(BuildContext context) {
    return Localizations.of<ISpectGeneratedLocalization>(
      context,
      ISpectGeneratedLocalization,
    );
  }

  static const LocalizationsDelegate<ISpectGeneratedLocalization> delegate =
      _ISpectGeneratedLocalizationDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('ckb'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('ja'),
    Locale('kk'),
    Locale('ko'),
    Locale('ku'),
    Locale('pt'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @addingAttachmentsToIssue.
  ///
  /// In en, this message translates to:
  /// **'Adding attachments to issue'**
  String get addingAttachmentsToIssue;

  /// No description provided for @addingStatusToIssue.
  ///
  /// In en, this message translates to:
  /// **'Adding status to issue'**
  String get addingStatusToIssue;

  /// No description provided for @aiChat.
  ///
  /// In en, this message translates to:
  /// **'AI Chat'**
  String get aiChat;

  /// No description provided for @aiWelcomeMessage.
  ///
  /// In en, this message translates to:
  /// **'Hello! How can I help you?'**
  String get aiWelcomeMessage;

  /// No description provided for @allLogsCopied.
  ///
  /// In en, this message translates to:
  /// **'All logs copied to clipboard'**
  String get allLogsCopied;

  /// No description provided for @analyticsLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Event tracked and sent to analytics'**
  String get analyticsLogDesc;

  /// No description provided for @apiToken.
  ///
  /// In en, this message translates to:
  /// **'API token'**
  String get apiToken;

  /// No description provided for @appData.
  ///
  /// In en, this message translates to:
  /// **'App data'**
  String get appData;

  /// No description provided for @appInfo.
  ///
  /// In en, this message translates to:
  /// **'Check device info & package info'**
  String get appInfo;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get appVersion;

  /// No description provided for @attachmentsAdded.
  ///
  /// In en, this message translates to:
  /// **'Attachments added'**
  String get attachmentsAdded;

  /// No description provided for @authorize.
  ///
  /// In en, this message translates to:
  /// **'Authorize'**
  String get authorize;

  /// No description provided for @backToHome.
  ///
  /// In en, this message translates to:
  /// **'Go back to the main page'**
  String get backToHome;

  /// No description provided for @basicSettings.
  ///
  /// In en, this message translates to:
  /// **'Basic settings'**
  String get basicSettings;

  /// No description provided for @blocCloseLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Component closed and will no longer update'**
  String get blocCloseLogDesc;

  /// No description provided for @blocCreateLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Component was initialized and started working'**
  String get blocCreateLogDesc;

  /// No description provided for @blocEventLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Received a command to do something'**
  String get blocEventLogDesc;

  /// No description provided for @blocTransitionLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Changed state in response to a command'**
  String get blocTransitionLogDesc;

  /// No description provided for @blocStateLogDesc.
  ///
  /// In en, this message translates to:
  /// **'State changed (works for both commands and direct updates)'**
  String get blocStateLogDesc;

  /// No description provided for @blocDoneLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Finished processing a command'**
  String get blocDoneLogDesc;

  /// No description provided for @blocErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Error occurred while processing a command'**
  String get blocErrorLogDesc;

  /// No description provided for @buildVersion.
  ///
  /// In en, this message translates to:
  /// **'Build version'**
  String get buildVersion;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get cacheCleared;

  /// No description provided for @cacheSize.
  ///
  /// In en, this message translates to:
  /// **'Cache size: {size}'**
  String cacheSize(Object size);

  /// No description provided for @changeEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Change current environment'**
  String get changeEnvironment;

  /// No description provided for @changeProject.
  ///
  /// In en, this message translates to:
  /// **'Change project'**
  String get changeProject;

  /// No description provided for @changeTheme.
  ///
  /// In en, this message translates to:
  /// **'Change theme'**
  String get changeTheme;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @clearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get clearCache;

  /// No description provided for @collapseLogs.
  ///
  /// In en, this message translates to:
  /// **'Collapse logs'**
  String get collapseLogs;

  /// No description provided for @common.
  ///
  /// In en, this message translates to:
  /// **'Common'**
  String get common;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copyAllLogs.
  ///
  /// In en, this message translates to:
  /// **'Copy all logs'**
  String get copyAllLogs;

  /// No description provided for @counterTimesText.
  ///
  /// In en, this message translates to:
  /// **'You have pushed the button this many times: {number}'**
  String counterTimesText(Object number);

  /// No description provided for @createIssue.
  ///
  /// In en, this message translates to:
  /// **'Create issue'**
  String get createIssue;

  /// No description provided for @createJiraIssue.
  ///
  /// In en, this message translates to:
  /// **'Create Jira Issue'**
  String get createJiraIssue;

  /// No description provided for @creatingIssue.
  ///
  /// In en, this message translates to:
  /// **'Creating issue'**
  String get creatingIssue;

  /// No description provided for @criticalLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Critical error that needs immediate attention'**
  String get criticalLogDesc;

  /// No description provided for @data.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get data;

  /// No description provided for @debugLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Technical details for developers to analyze behavior'**
  String get debugLogDesc;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @draw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get draw;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @environmentTapNumber.
  ///
  /// In en, this message translates to:
  /// **'Taps remaining to open dialog: {number}'**
  String environmentTapNumber(Object number);

  /// No description provided for @errorCacheClearing.
  ///
  /// In en, this message translates to:
  /// **'Error on clearing cache'**
  String get errorCacheClearing;

  /// No description provided for @errorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong in the app'**
  String get errorLogDesc;

  /// No description provided for @errorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error message'**
  String get errorMessage;

  /// No description provided for @errorType.
  ///
  /// In en, this message translates to:
  /// **'Error type'**
  String get errorType;

  /// No description provided for @exceptionLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error occurred'**
  String get exceptionLogDesc;

  /// No description provided for @expandLogs.
  ///
  /// In en, this message translates to:
  /// **'Expand logs'**
  String get expandLogs;

  /// No description provided for @feedbackDescriptionText.
  ///
  /// In en, this message translates to:
  /// **'Describe the problem'**
  String get feedbackDescriptionText;

  /// No description provided for @fieldIsRequired.
  ///
  /// In en, this message translates to:
  /// **'Field is required'**
  String get fieldIsRequired;

  /// No description provided for @finished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finished;

  /// No description provided for @fix.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get fix;

  /// No description provided for @fullURL.
  ///
  /// In en, this message translates to:
  /// **'Full URL'**
  String get fullURL;

  /// No description provided for @generateReport.
  ///
  /// In en, this message translates to:
  /// **'Generate a report'**
  String get generateReport;

  /// No description provided for @goToLogger.
  ///
  /// In en, this message translates to:
  /// **'Go to logger'**
  String get goToLogger;

  /// No description provided for @goodLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Operation completed successfully'**
  String get goodLogDesc;

  /// No description provided for @headers.
  ///
  /// In en, this message translates to:
  /// **'Headers'**
  String get headers;

  /// No description provided for @hidePanel.
  ///
  /// In en, this message translates to:
  /// **'Hide panel'**
  String get hidePanel;

  /// No description provided for @httpErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Server request failed'**
  String get httpErrorLogDesc;

  /// No description provided for @httpRequestLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Request sent to server'**
  String get httpRequestLogDesc;

  /// No description provided for @httpResponseLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Response received from server'**
  String get httpResponseLogDesc;

  /// No description provided for @infoLogDesc.
  ///
  /// In en, this message translates to:
  /// **'General information about what\'s happening'**
  String get infoLogDesc;

  /// No description provided for @initializationFailed.
  ///
  /// In en, this message translates to:
  /// **'Initialization failed'**
  String get initializationFailed;

  /// No description provided for @issueCreated.
  ///
  /// In en, this message translates to:
  /// **'Issue successfully created'**
  String get issueCreated;

  /// No description provided for @jiraInstruction.
  ///
  /// In en, this message translates to:
  /// **'1. Go to your Jira website.\n2. Click on your Profile avatar in the bottom left corner.\n3. Click on Profile.\n4. Click Manage your account.\n5. Select Security.\n6. Scroll down to Create and manage API tokens and click on it.\n7. Create a token, then copy and paste it.'**
  String get jiraInstruction;

  /// No description provided for @logItemCopied.
  ///
  /// In en, this message translates to:
  /// **'Log item copied to clipboard'**
  String get logItemCopied;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logout;

  /// No description provided for @logsCount.
  ///
  /// In en, this message translates to:
  /// **'Logs count'**
  String get logsCount;

  /// No description provided for @method.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get method;

  /// No description provided for @navigate.
  ///
  /// In en, this message translates to:
  /// **'Navigate'**
  String get navigate;

  /// No description provided for @notFound.
  ///
  /// In en, this message translates to:
  /// **'not found'**
  String get notFound;

  /// No description provided for @noResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try a different query or adjust filters'**
  String get noResultsHint;

  /// No description provided for @otherLogsForDevelopers.
  ///
  /// In en, this message translates to:
  /// **'Other logs are already being used by developers'**
  String get otherLogsForDevelopers;

  /// No description provided for @pageNotFound.
  ///
  /// In en, this message translates to:
  /// **'Oops, the page on this path was not found'**
  String get pageNotFound;

  /// No description provided for @path.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get path;

  /// No description provided for @performanceTracker.
  ///
  /// In en, this message translates to:
  /// **'Performance tracking'**
  String get performanceTracker;

  /// No description provided for @pickedImages.
  ///
  /// In en, this message translates to:
  /// **'Picked images'**
  String get pickedImages;

  /// No description provided for @pleaseAuthToJira.
  ///
  /// In en, this message translates to:
  /// **'Please authorize to Jira'**
  String get pleaseAuthToJira;

  /// No description provided for @pleaseCheckAuthCred.
  ///
  /// In en, this message translates to:
  /// **'An error has occurred. Please check the authorization data.'**
  String get pleaseCheckAuthCred;

  /// No description provided for @pleaseSelectYourProject.
  ///
  /// In en, this message translates to:
  /// **'Now, please select a project'**
  String get pleaseSelectYourProject;

  /// No description provided for @printLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Message printed to console'**
  String get printLogDesc;

  /// No description provided for @previewTruncated.
  ///
  /// In en, this message translates to:
  /// **'Preview truncated'**
  String get previewTruncated;

  /// No description provided for @projectDomain.
  ///
  /// In en, this message translates to:
  /// **'Project domain'**
  String get projectDomain;

  /// No description provided for @projectWasSelected.
  ///
  /// In en, this message translates to:
  /// **'Project was selected'**
  String get projectWasSelected;

  /// No description provided for @requestHeaders.
  ///
  /// In en, this message translates to:
  /// **'Request headers'**
  String get requestHeaders;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @reverseLogs.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get reverseLogs;

  /// No description provided for @riverpodAddLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Data provider created'**
  String get riverpodAddLogDesc;

  /// No description provided for @riverpodDisposeLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Data provider removed'**
  String get riverpodDisposeLogDesc;

  /// No description provided for @riverpodFailLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Data provider encountered an error'**
  String get riverpodFailLogDesc;

  /// No description provided for @riverpodUpdateLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Data provider updated'**
  String get riverpodUpdateLogDesc;

  /// No description provided for @routeLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Navigated to a different screen'**
  String get routeLogDesc;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @selectAssignee.
  ///
  /// In en, this message translates to:
  /// **'Select assignee'**
  String get selectAssignee;

  /// No description provided for @selectBoard.
  ///
  /// In en, this message translates to:
  /// **'Select board'**
  String get selectBoard;

  /// No description provided for @selectIssueType.
  ///
  /// In en, this message translates to:
  /// **'Select issue type'**
  String get selectIssueType;

  /// No description provided for @selectLabel.
  ///
  /// In en, this message translates to:
  /// **'Select label'**
  String get selectLabel;

  /// No description provided for @selectPriority.
  ///
  /// In en, this message translates to:
  /// **'Select priority'**
  String get selectPriority;

  /// No description provided for @selectSprint.
  ///
  /// In en, this message translates to:
  /// **'Select sprint'**
  String get selectSprint;

  /// No description provided for @selectStatus.
  ///
  /// In en, this message translates to:
  /// **'Select status'**
  String get selectStatus;

  /// No description provided for @sendIssue.
  ///
  /// In en, this message translates to:
  /// **'Send issue'**
  String get sendIssue;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareLogsFile.
  ///
  /// In en, this message translates to:
  /// **'Share log file'**
  String get shareLogsFile;

  /// No description provided for @statusCode.
  ///
  /// In en, this message translates to:
  /// **'Status code'**
  String get statusCode;

  /// No description provided for @statusMessage.
  ///
  /// In en, this message translates to:
  /// **'Status message'**
  String get statusMessage;

  /// No description provided for @submitButtonText.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submitButtonText;

  /// No description provided for @successfullyAuthorized.
  ///
  /// In en, this message translates to:
  /// **'You have successfully logged in'**
  String get successfullyAuthorized;

  /// No description provided for @summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// No description provided for @iSpectifyBlocClosesCount.
  ///
  /// In en, this message translates to:
  /// **'BLoC closes count: {text}'**
  String iSpectifyBlocClosesCount(Object text);

  /// No description provided for @iSpectifyBlocCreatesCount.
  ///
  /// In en, this message translates to:
  /// **'BLoC creates count: {text}'**
  String iSpectifyBlocCreatesCount(Object text);

  /// No description provided for @iSpectifyBlocEventsCount.
  ///
  /// In en, this message translates to:
  /// **'BLoC events count: {text}'**
  String iSpectifyBlocEventsCount(Object text);

  /// No description provided for @iSpectifyBlocTransitionCount.
  ///
  /// In en, this message translates to:
  /// **'BLoC transitions count: {text}'**
  String iSpectifyBlocTransitionCount(Object text);

  /// No description provided for @iSpectifyHttpFailuresCount.
  ///
  /// In en, this message translates to:
  /// **'HTTP failure logs count: {text}'**
  String iSpectifyHttpFailuresCount(Object text);

  /// No description provided for @iSpectifyHttpRequestsCount.
  ///
  /// In en, this message translates to:
  /// **'HTTP request logs count: {text}'**
  String iSpectifyHttpRequestsCount(Object text);

  /// No description provided for @iSpectifyHttpResponsesCount.
  ///
  /// In en, this message translates to:
  /// **'HTTP response logs count: {text}'**
  String iSpectifyHttpResponsesCount(Object text);

  /// No description provided for @iSpectifyLogsInfo.
  ///
  /// In en, this message translates to:
  /// **'Info about logs'**
  String get iSpectifyLogsInfo;

  /// No description provided for @iSpectifyRiverpodAddCount.
  ///
  /// In en, this message translates to:
  /// **'Riverpod adds count: {text}'**
  String iSpectifyRiverpodAddCount(Object text);

  /// No description provided for @iSpectifyRiverpodDisposeCount.
  ///
  /// In en, this message translates to:
  /// **'Riverpod disposes count: {text}'**
  String iSpectifyRiverpodDisposeCount(Object text);

  /// No description provided for @iSpectifyRiverpodFailsCount.
  ///
  /// In en, this message translates to:
  /// **'Riverpod fails count: {text}'**
  String iSpectifyRiverpodFailsCount(Object text);

  /// No description provided for @iSpectifyRiverpodUpdateCount.
  ///
  /// In en, this message translates to:
  /// **'Riverpod updates count: {text}'**
  String iSpectifyRiverpodUpdateCount(Object text);

  /// No description provided for @iSpectifyTypeAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Event logging method'**
  String get iSpectifyTypeAnalytics;

  /// No description provided for @iSpectifyTypeAnalyticsCount.
  ///
  /// In en, this message translates to:
  /// **'Number of track logs: {text}'**
  String iSpectifyTypeAnalyticsCount(Object text);

  /// No description provided for @iSpectifyTypeBloc.
  ///
  /// In en, this message translates to:
  /// **'BLoC'**
  String get iSpectifyTypeBloc;

  /// No description provided for @iSpectifyTypeDebug.
  ///
  /// In en, this message translates to:
  /// **'Verbose & debug'**
  String get iSpectifyTypeDebug;

  /// No description provided for @iSpectifyTypeDebugCount.
  ///
  /// In en, this message translates to:
  /// **'Verbose and debug logs count: {text}'**
  String iSpectifyTypeDebugCount(Object text);

  /// No description provided for @iSpectifyTypeErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get iSpectifyTypeErrors;

  /// No description provided for @iSpectifyTypeErrorsCount.
  ///
  /// In en, this message translates to:
  /// **'Error logs count: {text}'**
  String iSpectifyTypeErrorsCount(Object text);

  /// No description provided for @iSpectifyTypeExceptions.
  ///
  /// In en, this message translates to:
  /// **'Exceptions'**
  String get iSpectifyTypeExceptions;

  /// No description provided for @iSpectifyTypeExceptionsCount.
  ///
  /// In en, this message translates to:
  /// **'Exception logs count: {text}'**
  String iSpectifyTypeExceptionsCount(Object text);

  /// No description provided for @iSpectifyTypeGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get iSpectifyTypeGood;

  /// No description provided for @iSpectifyTypeGoodCount.
  ///
  /// In en, this message translates to:
  /// **'Good logs count: {text}'**
  String iSpectifyTypeGoodCount(Object text);

  /// No description provided for @iSpectifyTypeHttp.
  ///
  /// In en, this message translates to:
  /// **'HTTP requests'**
  String get iSpectifyTypeHttp;

  /// No description provided for @iSpectifyTypeInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get iSpectifyTypeInfo;

  /// No description provided for @iSpectifyTypeInfoCount.
  ///
  /// In en, this message translates to:
  /// **'Info logs count: {text}'**
  String iSpectifyTypeInfoCount(Object text);

  /// No description provided for @iSpectifyTypePrint.
  ///
  /// In en, this message translates to:
  /// **'Print method'**
  String get iSpectifyTypePrint;

  /// No description provided for @iSpectifyTypePrintCount.
  ///
  /// In en, this message translates to:
  /// **'Print method logs count: {text}'**
  String iSpectifyTypePrintCount(Object text);

  /// No description provided for @iSpectifyTypeProvider.
  ///
  /// In en, this message translates to:
  /// **'Providers'**
  String get iSpectifyTypeProvider;

  /// No description provided for @iSpectifyTypeProviderCount.
  ///
  /// In en, this message translates to:
  /// **'Provider logs count: {text}'**
  String iSpectifyTypeProviderCount(Object text);

  /// No description provided for @providerLogDesc.
  ///
  /// In en, this message translates to:
  /// **'State provider activity logged'**
  String get providerLogDesc;

  /// No description provided for @iSpectifyTypeRiverpod.
  ///
  /// In en, this message translates to:
  /// **'Riverpod'**
  String get iSpectifyTypeRiverpod;

  /// No description provided for @iSpectifyTypeWarnings.
  ///
  /// In en, this message translates to:
  /// **'Warnings'**
  String get iSpectifyTypeWarnings;

  /// No description provided for @iSpectifyTypeWarningsCount.
  ///
  /// In en, this message translates to:
  /// **'Warning logs count: {text}'**
  String iSpectifyTypeWarningsCount(Object text);

  /// No description provided for @testerLogDesc.
  ///
  /// In en, this message translates to:
  /// **'It will be useful for testers to know about these logs'**
  String get testerLogDesc;

  /// No description provided for @totalFilesCount.
  ///
  /// In en, this message translates to:
  /// **'Total files count: {number}'**
  String totalFilesCount(Object number);

  /// No description provided for @turnOffInspector.
  ///
  /// In en, this message translates to:
  /// **'Turn off inspector'**
  String get turnOffInspector;

  /// No description provided for @turnOnInspector.
  ///
  /// In en, this message translates to:
  /// **'Turn on inspector'**
  String get turnOnInspector;

  /// No description provided for @typeMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get typeMessage;

  /// No description provided for @uploadImages.
  ///
  /// In en, this message translates to:
  /// **'Upload images'**
  String get uploadImages;

  /// No description provided for @useConsoleLogs.
  ///
  /// In en, this message translates to:
  /// **'Use console logs'**
  String get useConsoleLogs;

  /// No description provided for @useHistory.
  ///
  /// In en, this message translates to:
  /// **'Use history'**
  String get useHistory;

  /// No description provided for @userEmail.
  ///
  /// In en, this message translates to:
  /// **'User email'**
  String get userEmail;

  /// No description provided for @verboseLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Detailed technical information for debugging'**
  String get verboseLogDesc;

  /// No description provided for @viewAndManageData.
  ///
  /// In en, this message translates to:
  /// **'Viewing and managing application data'**
  String get viewAndManageData;

  /// No description provided for @warningLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Potential issue that might cause problems'**
  String get warningLogDesc;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @youAlreadyInLogger.
  ///
  /// In en, this message translates to:
  /// **'You are already in the logger page'**
  String get youAlreadyInLogger;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get noData;

  /// No description provided for @shareLogFull.
  ///
  /// In en, this message translates to:
  /// **'Share full log'**
  String get shareLogFull;

  /// No description provided for @copyToClipboardTruncated.
  ///
  /// In en, this message translates to:
  /// **'Copy summary to clipboard'**
  String get copyToClipboardTruncated;

  /// No description provided for @viewThemeScheme.
  ///
  /// In en, this message translates to:
  /// **'View Theme Scheme screen'**
  String get viewThemeScheme;

  /// No description provided for @takeScreenshotFeedback.
  ///
  /// In en, this message translates to:
  /// **'Take a screenshot and send feedback'**
  String get takeScreenshotFeedback;

  /// No description provided for @zoomPickColor.
  ///
  /// In en, this message translates to:
  /// **'Zoom in and pick a color'**
  String get zoomPickColor;

  /// No description provided for @inspectWidgets.
  ///
  /// In en, this message translates to:
  /// **'Inspect widgets on the screen'**
  String get inspectWidgets;

  /// No description provided for @togglePerformanceTracking.
  ///
  /// In en, this message translates to:
  /// **'Toggle performance tracking'**
  String get togglePerformanceTracking;

  /// No description provided for @openLogViewer.
  ///
  /// In en, this message translates to:
  /// **'Open the log viewer'**
  String get openLogViewer;

  /// No description provided for @backToMainScreen.
  ///
  /// In en, this message translates to:
  /// **'Back to the main screen'**
  String get backToMainScreen;

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @performance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get performance;

  /// No description provided for @inspector.
  ///
  /// In en, this message translates to:
  /// **'Inspector'**
  String get inspector;

  /// No description provided for @colorPicker.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get colorPicker;

  /// No description provided for @composer.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get composer;

  /// No description provided for @navigationFlow.
  ///
  /// In en, this message translates to:
  /// **'Navigation Flow'**
  String get navigationFlow;

  /// No description provided for @noNavigationTransitions.
  ///
  /// In en, this message translates to:
  /// **'No navigation transitions recorded'**
  String get noNavigationTransitions;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @selectedTransition.
  ///
  /// In en, this message translates to:
  /// **'Selected Transition'**
  String get selectedTransition;

  /// No description provided for @dailySessions.
  ///
  /// In en, this message translates to:
  /// **'Daily Sessions'**
  String get dailySessions;

  /// No description provided for @logViewer.
  ///
  /// In en, this message translates to:
  /// **'Log Viewer'**
  String get logViewer;

  /// No description provided for @sessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessions;

  /// No description provided for @clearAllSessions.
  ///
  /// In en, this message translates to:
  /// **'Clear all sessions'**
  String get clearAllSessions;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @copyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get copyPath;

  /// No description provided for @openPath.
  ///
  /// In en, this message translates to:
  /// **'Open path'**
  String get openPath;

  /// No description provided for @loadFileContent.
  ///
  /// In en, this message translates to:
  /// **'Load file content'**
  String get loadFileContent;

  /// No description provided for @chooseHowToLoadYourFile.
  ///
  /// In en, this message translates to:
  /// **'Choose how to load your file'**
  String get chooseHowToLoadYourFile;

  /// No description provided for @pasteContent.
  ///
  /// In en, this message translates to:
  /// **'Paste content'**
  String get pasteContent;

  /// No description provided for @pasteTxtOrJsonHere.
  ///
  /// In en, this message translates to:
  /// **'Copy .txt or .json file content and paste it here'**
  String get pasteTxtOrJsonHere;

  /// No description provided for @pickFiles.
  ///
  /// In en, this message translates to:
  /// **'Pick files'**
  String get pickFiles;

  /// No description provided for @selectTxtOrJsonFromDevice.
  ///
  /// In en, this message translates to:
  /// **'Select .txt or .json files from your device'**
  String get selectTxtOrJsonFromDevice;

  /// No description provided for @onlyTxtAndJsonSupported.
  ///
  /// In en, this message translates to:
  /// **'Only .txt and .json files are supported (max 10MB)'**
  String get onlyTxtAndJsonSupported;

  /// No description provided for @and.
  ///
  /// In en, this message translates to:
  /// **'and'**
  String get and;

  /// No description provided for @onlyExtensionsSupported.
  ///
  /// In en, this message translates to:
  /// **'Only {extensions} files are supported (max {max})'**
  String onlyExtensionsSupported(Object extensions, Object max);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @pasteYourFileContentBelow.
  ///
  /// In en, this message translates to:
  /// **'Paste your file content below:'**
  String get pasteYourFileContentBelow;

  /// No description provided for @pasteYourTxtOrJsonFileContentHere.
  ///
  /// In en, this message translates to:
  /// **'Paste your .txt or .json file content here...'**
  String get pasteYourTxtOrJsonFileContentHere;

  /// No description provided for @process.
  ///
  /// In en, this message translates to:
  /// **'Process'**
  String get process;

  /// No description provided for @confirmClearAllDailySessions.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to clear all daily sessions?'**
  String get confirmClearAllDailySessions;

  /// No description provided for @dailySessionsRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Daily sessions refreshed'**
  String get dailySessionsRefreshed;

  /// No description provided for @sessionsPathCopied.
  ///
  /// In en, this message translates to:
  /// **'Sessions Path Copied'**
  String get sessionsPathCopied;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @fileSize.
  ///
  /// In en, this message translates to:
  /// **'File size'**
  String get fileSize;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @wsSentLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Message sent through WebSocket connection'**
  String get wsSentLogDesc;

  /// No description provided for @wsReceivedLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Message received through WebSocket connection'**
  String get wsReceivedLogDesc;

  /// No description provided for @wsStateLogDesc.
  ///
  /// In en, this message translates to:
  /// **'WebSocket connection state changed'**
  String get wsStateLogDesc;

  /// No description provided for @dbQueryLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Database request executed'**
  String get dbQueryLogDesc;

  /// No description provided for @dbResultLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Database returned results'**
  String get dbResultLogDesc;

  /// No description provided for @dbErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Database operation failed'**
  String get dbErrorLogDesc;

  /// No description provided for @reverseLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Change the display order of logs from newest-first to oldest-first or vice versa'**
  String get reverseLogsDesc;

  /// No description provided for @copyAllLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Copy all log entries to the clipboard as text'**
  String get copyAllLogsDesc;

  /// No description provided for @expandLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Show full details for all log entries'**
  String get expandLogsDesc;

  /// No description provided for @collapseLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Collapse all log entries to a compact view'**
  String get collapseLogsDesc;

  /// No description provided for @clearHistoryDesc.
  ///
  /// In en, this message translates to:
  /// **'Remove all saved log entries from memory'**
  String get clearHistoryDesc;

  /// No description provided for @shareLogsFileDesc.
  ///
  /// In en, this message translates to:
  /// **'Export logs as a file and share via system share sheet'**
  String get shareLogsFileDesc;

  /// No description provided for @navigationFlowDesc.
  ///
  /// In en, this message translates to:
  /// **'View the sequence of screen transitions in your app'**
  String get navigationFlowDesc;

  /// No description provided for @dailySessionsDesc.
  ///
  /// In en, this message translates to:
  /// **'Browse log files saved from previous app sessions'**
  String get dailySessionsDesc;

  /// No description provided for @logViewerDesc.
  ///
  /// In en, this message translates to:
  /// **'Open an external log viewer to inspect log files'**
  String get logViewerDesc;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get deselectAll;

  /// No description provided for @groupHttp.
  ///
  /// In en, this message translates to:
  /// **'HTTP'**
  String get groupHttp;

  /// No description provided for @groupBloc.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get groupBloc;

  /// No description provided for @groupRiverpod.
  ///
  /// In en, this message translates to:
  /// **'Riverpod'**
  String get groupRiverpod;

  /// No description provided for @groupWebSocket.
  ///
  /// In en, this message translates to:
  /// **'WebSocket'**
  String get groupWebSocket;

  /// No description provided for @groupDatabase.
  ///
  /// In en, this message translates to:
  /// **'Database'**
  String get groupDatabase;

  /// No description provided for @groupNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get groupNavigation;

  /// No description provided for @groupGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get groupGeneral;

  /// No description provided for @categoryAuth.
  ///
  /// In en, this message translates to:
  /// **'Auth'**
  String get categoryAuth;

  /// No description provided for @categoryStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get categoryStorage;

  /// No description provided for @categoryPush.
  ///
  /// In en, this message translates to:
  /// **'Push'**
  String get categoryPush;

  /// No description provided for @categoryPayment.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get categoryPayment;

  /// No description provided for @categoryAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get categoryAnalytics;

  /// No description provided for @categorySse.
  ///
  /// In en, this message translates to:
  /// **'SSE'**
  String get categorySse;

  /// No description provided for @categoryGrpc.
  ///
  /// In en, this message translates to:
  /// **'gRPC'**
  String get categoryGrpc;

  /// No description provided for @categoryGraphql.
  ///
  /// In en, this message translates to:
  /// **'GraphQL'**
  String get categoryGraphql;

  /// No description provided for @wsErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'WebSocket connection error'**
  String get wsErrorLogDesc;

  /// No description provided for @authSuccessLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Authentication successful'**
  String get authSuccessLogDesc;

  /// No description provided for @authErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get authErrorLogDesc;

  /// No description provided for @storageResultLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Storage operation completed'**
  String get storageResultLogDesc;

  /// No description provided for @storageQueryLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Storage query executed'**
  String get storageQueryLogDesc;

  /// No description provided for @storageErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Storage operation failed'**
  String get storageErrorLogDesc;

  /// No description provided for @pushReceivedLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Push notification received'**
  String get pushReceivedLogDesc;

  /// No description provided for @pushSentLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Push notification sent'**
  String get pushSentLogDesc;

  /// No description provided for @pushErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Push notification error'**
  String get pushErrorLogDesc;

  /// No description provided for @paymentSuccessLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Payment completed'**
  String get paymentSuccessLogDesc;

  /// No description provided for @paymentErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Payment failed'**
  String get paymentErrorLogDesc;

  /// No description provided for @stateChangeLogDesc.
  ///
  /// In en, this message translates to:
  /// **'State changed'**
  String get stateChangeLogDesc;

  /// No description provided for @stateErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'State management error'**
  String get stateErrorLogDesc;

  /// No description provided for @sseReceivedLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Server-Sent Event received'**
  String get sseReceivedLogDesc;

  /// No description provided for @sseErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'SSE connection error'**
  String get sseErrorLogDesc;

  /// No description provided for @grpcRequestLogDesc.
  ///
  /// In en, this message translates to:
  /// **'gRPC request sent'**
  String get grpcRequestLogDesc;

  /// No description provided for @grpcResponseLogDesc.
  ///
  /// In en, this message translates to:
  /// **'gRPC response received'**
  String get grpcResponseLogDesc;

  /// No description provided for @grpcErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'gRPC call failed'**
  String get grpcErrorLogDesc;

  /// No description provided for @graphqlRequestLogDesc.
  ///
  /// In en, this message translates to:
  /// **'GraphQL query sent'**
  String get graphqlRequestLogDesc;

  /// No description provided for @graphqlResponseLogDesc.
  ///
  /// In en, this message translates to:
  /// **'GraphQL response received'**
  String get graphqlResponseLogDesc;

  /// No description provided for @graphqlErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'GraphQL operation failed'**
  String get graphqlErrorLogDesc;

  /// No description provided for @performanceJankLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Frame exceeded the target budget'**
  String get performanceJankLogDesc;

  /// No description provided for @performanceErrorLogDesc.
  ///
  /// In en, this message translates to:
  /// **'Performance instrumentation error'**
  String get performanceErrorLogDesc;

  /// No description provided for @userActionLogDesc.
  ///
  /// In en, this message translates to:
  /// **'A tap or long press on a widget'**
  String get userActionLogDesc;

  /// No description provided for @appLifecycleLogDesc.
  ///
  /// In en, this message translates to:
  /// **'The app moved to the background, returned, or was low on memory'**
  String get appLifecycleLogDesc;

  /// No description provided for @appChangeLogDesc.
  ///
  /// In en, this message translates to:
  /// **'A change ISpect made to the app'**
  String get appChangeLogDesc;

  /// No description provided for @launchEndLogDesc.
  ///
  /// In en, this message translates to:
  /// **'How a previous launch of the app ended'**
  String get launchEndLogDesc;

  /// No description provided for @categoryUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get categoryUser;

  /// No description provided for @transitionPush.
  ///
  /// In en, this message translates to:
  /// **'Push'**
  String get transitionPush;

  /// No description provided for @transitionPop.
  ///
  /// In en, this message translates to:
  /// **'Pop'**
  String get transitionPop;

  /// No description provided for @transitionReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get transitionReplace;

  /// No description provided for @transitionRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get transitionRemove;

  /// No description provided for @transitionStartUserGesture.
  ///
  /// In en, this message translates to:
  /// **'Start User Gesture'**
  String get transitionStartUserGesture;

  /// No description provided for @transitionStopUserGesture.
  ///
  /// In en, this message translates to:
  /// **'Stop User Gesture'**
  String get transitionStopUserGesture;

  /// No description provided for @copyAsCurl.
  ///
  /// In en, this message translates to:
  /// **'Copy as cURL'**
  String get copyAsCurl;

  /// No description provided for @relativeJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get relativeJustNow;

  /// No description provided for @relativeSecondsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} sec ago'**
  String relativeSecondsAgo(int count);

  /// No description provided for @relativeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String relativeMinutesAgo(int count);

  /// No description provided for @relativeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String relativeHoursAgo(int count);

  /// No description provided for @showOnlyThisType.
  ///
  /// In en, this message translates to:
  /// **'Show only this type'**
  String get showOnlyThisType;

  /// No description provided for @hideThisType.
  ///
  /// In en, this message translates to:
  /// **'Hide this type'**
  String get hideThisType;

  /// No description provided for @clearAllFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear all filters'**
  String get clearAllFilters;

  /// No description provided for @httpRequest.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get httpRequest;

  /// No description provided for @httpResponse.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get httpResponse;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @groupRepeatedLogs.
  ///
  /// In en, this message translates to:
  /// **'Group identical logs'**
  String get groupRepeatedLogs;

  /// No description provided for @identicalLogCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} identical log} other{{count} identical logs}}'**
  String identicalLogCount(int count);

  /// No description provided for @nextError.
  ///
  /// In en, this message translates to:
  /// **'Next error'**
  String get nextError;

  /// No description provided for @previousError.
  ///
  /// In en, this message translates to:
  /// **'Previous error'**
  String get previousError;

  /// No description provided for @timeGapSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count} sec gap'**
  String timeGapSeconds(int count);

  /// No description provided for @timeGapMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min gap'**
  String timeGapMinutes(int count);

  /// No description provided for @timeGapHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h gap'**
  String timeGapHours(int count);

  /// No description provided for @identicalRequestCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} identical request} other{{count} identical requests}}'**
  String identicalRequestCount(int count);

  /// No description provided for @showAllRepeats.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String showAllRepeats(int count);

  /// No description provided for @groupHttpLogs.
  ///
  /// In en, this message translates to:
  /// **'Group HTTP Logs'**
  String get groupHttpLogs;

  /// No description provided for @groupHttpLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Group related HTTP requests and responses together'**
  String get groupHttpLogsDesc;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @ungroupHttpLogs.
  ///
  /// In en, this message translates to:
  /// **'Ungroup HTTP Logs'**
  String get ungroupHttpLogs;

  /// No description provided for @ungroupHttpLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Show HTTP requests and responses as separate entries'**
  String get ungroupHttpLogsDesc;

  /// No description provided for @tips.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get tips;

  /// No description provided for @tipSearchLogs.
  ///
  /// In en, this message translates to:
  /// **'Search logs by text - searches full JSON body too'**
  String get tipSearchLogs;

  /// No description provided for @tipLongPress.
  ///
  /// In en, this message translates to:
  /// **'Long press a log card for quick actions'**
  String get tipLongPress;

  /// No description provided for @tipFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter by log type with the chips under the filter button'**
  String get tipFilter;

  /// No description provided for @tipExpand.
  ///
  /// In en, this message translates to:
  /// **'Tap expand to view full JSON with search'**
  String get tipExpand;

  /// No description provided for @tipKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Use arrow keys to navigate, Enter to open, / to search'**
  String get tipKeyboard;

  /// No description provided for @tipNavigationFlow.
  ///
  /// In en, this message translates to:
  /// **'Open Navigation Flow from More options to see route history visually'**
  String get tipNavigationFlow;

  /// No description provided for @tipShareSession.
  ///
  /// In en, this message translates to:
  /// **'Share the log file for bug reports - payloads are auto-redacted'**
  String get tipShareSession;

  /// No description provided for @tipReverseLogs.
  ///
  /// In en, this message translates to:
  /// **'Log order, HTTP grouping and other display options are under the filter button'**
  String get tipReverseLogs;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @compare.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get compare;

  /// No description provided for @cancelCompare.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelCompare;

  /// No description provided for @tapWidgetToCompare.
  ///
  /// In en, this message translates to:
  /// **'Tap a widget to compare'**
  String get tapWidgetToCompare;

  /// No description provided for @comparedWith.
  ///
  /// In en, this message translates to:
  /// **'Compared with'**
  String get comparedWith;

  /// No description provided for @distanceLeft.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get distanceLeft;

  /// No description provided for @distanceTop.
  ///
  /// In en, this message translates to:
  /// **'top'**
  String get distanceTop;

  /// No description provided for @distanceRight.
  ///
  /// In en, this message translates to:
  /// **'right'**
  String get distanceRight;

  /// No description provided for @distanceBottom.
  ///
  /// In en, this message translates to:
  /// **'bottom'**
  String get distanceBottom;

  /// No description provided for @searchMode.
  ///
  /// In en, this message translates to:
  /// **'Search mode'**
  String get searchMode;

  /// No description provided for @logTypes.
  ///
  /// In en, this message translates to:
  /// **'Log types'**
  String get logTypes;

  /// No description provided for @includeSensitiveData.
  ///
  /// In en, this message translates to:
  /// **'Include sensitive data'**
  String get includeSensitiveData;

  /// No description provided for @correlationIdCopied.
  ///
  /// In en, this message translates to:
  /// **'ID copied. Paste it into the search bar to filter related logs.'**
  String get correlationIdCopied;

  /// No description provided for @downloadLogsFile.
  ///
  /// In en, this message translates to:
  /// **'Download log file'**
  String get downloadLogsFile;

  /// No description provided for @logsFileSaved.
  ///
  /// In en, this message translates to:
  /// **'File saved: {path}'**
  String logsFileSaved(String path);

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @previousMatch.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get previousMatch;

  /// No description provided for @nextMatch.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get nextMatch;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @composerTitle.
  ///
  /// In en, this message translates to:
  /// **'HTTP Composer'**
  String get composerTitle;

  /// No description provided for @composerSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get composerSend;

  /// No description provided for @composerMethod.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get composerMethod;

  /// No description provided for @composerClient.
  ///
  /// In en, this message translates to:
  /// **'Client'**
  String get composerClient;

  /// No description provided for @composerUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://api.example.com/path'**
  String get composerUrlHint;

  /// No description provided for @composerHeaders.
  ///
  /// In en, this message translates to:
  /// **'Headers'**
  String get composerHeaders;

  /// No description provided for @composerQueryParameters.
  ///
  /// In en, this message translates to:
  /// **'Query parameters'**
  String get composerQueryParameters;

  /// No description provided for @composerBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get composerBody;

  /// No description provided for @composerAddField.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get composerAddField;

  /// No description provided for @composerAddHeader.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get composerAddHeader;

  /// No description provided for @composerAddParameter.
  ///
  /// In en, this message translates to:
  /// **'Add parameter'**
  String get composerAddParameter;

  /// No description provided for @composerViewJson.
  ///
  /// In en, this message translates to:
  /// **'Open in JSON viewer'**
  String get composerViewJson;

  /// No description provided for @composerKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get composerKeyHint;

  /// No description provided for @composerValueHint.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get composerValueHint;

  /// No description provided for @composerAttachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach file'**
  String get composerAttachFile;

  /// No description provided for @composerResponse.
  ///
  /// In en, this message translates to:
  /// **'Response'**
  String get composerResponse;

  /// No description provided for @composerResponsePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Send a request to see the response'**
  String get composerResponsePlaceholder;

  /// No description provided for @composerNoClients.
  ///
  /// In en, this message translates to:
  /// **'Register a Dio or http client to send requests'**
  String get composerNoClients;

  /// No description provided for @composerErrorUrlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a URL'**
  String get composerErrorUrlRequired;

  /// No description provided for @composerErrorUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid absolute URL'**
  String get composerErrorUrlInvalid;

  /// No description provided for @composerErrorInvalidJson.
  ///
  /// In en, this message translates to:
  /// **'Body is not valid JSON'**
  String get composerErrorInvalidJson;

  /// No description provided for @composerErrorNoClient.
  ///
  /// In en, this message translates to:
  /// **'No client registered'**
  String get composerErrorNoClient;

  /// No description provided for @composerEditAndResend.
  ///
  /// In en, this message translates to:
  /// **'Edit & resend'**
  String get composerEditAndResend;

  /// No description provided for @settingsDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsDisplay;

  /// No description provided for @relativeTime.
  ///
  /// In en, this message translates to:
  /// **'Relative time'**
  String get relativeTime;

  /// No description provided for @absoluteTime.
  ///
  /// In en, this message translates to:
  /// **'Absolute time'**
  String get absoluteTime;

  /// No description provided for @compactUrls.
  ///
  /// In en, this message translates to:
  /// **'Compact URLs'**
  String get compactUrls;

  /// No description provided for @settingsTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get settingsTools;

  /// No description provided for @settingsAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsAdvanced;

  /// No description provided for @forwardErrorsToDeveloperLog.
  ///
  /// In en, this message translates to:
  /// **'Forward errors to dart:developer'**
  String get forwardErrorsToDeveloperLog;

  /// No description provided for @historyCapacity.
  ///
  /// In en, this message translates to:
  /// **'History capacity'**
  String get historyCapacity;

  /// No description provided for @historyCapacityDesc.
  ///
  /// In en, this message translates to:
  /// **'Logs kept in memory'**
  String get historyCapacityDesc;

  /// No description provided for @consoleTruncate.
  ///
  /// In en, this message translates to:
  /// **'Console truncate'**
  String get consoleTruncate;

  /// No description provided for @consoleTruncateDesc.
  ///
  /// In en, this message translates to:
  /// **'Max chars per console line'**
  String get consoleTruncateDesc;

  /// No description provided for @captureMode.
  ///
  /// In en, this message translates to:
  /// **'Capture mode'**
  String get captureMode;

  /// No description provided for @captureModeDesc.
  ///
  /// In en, this message translates to:
  /// **'Useful values or maximum isolation'**
  String get captureModeDesc;

  /// No description provided for @captureModeBalancedDesc.
  ///
  /// In en, this message translates to:
  /// **'Guarded formatters with bounded output'**
  String get captureModeBalancedDesc;

  /// No description provided for @captureModeStrict.
  ///
  /// In en, this message translates to:
  /// **'Strict'**
  String get captureModeStrict;

  /// No description provided for @captureModeStrictDesc.
  ///
  /// In en, this message translates to:
  /// **'Never run application formatters'**
  String get captureModeStrictDesc;

  /// No description provided for @profileBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get profileBalanced;

  /// No description provided for @resourceProfile.
  ///
  /// In en, this message translates to:
  /// **'Resource profile'**
  String get resourceProfile;

  /// No description provided for @resourceProfileDesc.
  ///
  /// In en, this message translates to:
  /// **'Capture, memory, import and export limits'**
  String get resourceProfileDesc;

  /// No description provided for @resourceProfileConstrained.
  ///
  /// In en, this message translates to:
  /// **'Constrained'**
  String get resourceProfileConstrained;

  /// No description provided for @resourceProfileConstrainedDesc.
  ///
  /// In en, this message translates to:
  /// **'Lower memory use for long sessions'**
  String get resourceProfileConstrainedDesc;

  /// No description provided for @resourceProfileBalancedDesc.
  ///
  /// In en, this message translates to:
  /// **'Useful diagnostics with bounded cost'**
  String get resourceProfileBalancedDesc;

  /// No description provided for @resourceProfileExtended.
  ///
  /// In en, this message translates to:
  /// **'Extended'**
  String get resourceProfileExtended;

  /// No description provided for @resourceProfileExtendedDesc.
  ///
  /// In en, this message translates to:
  /// **'Larger controlled internal handoffs'**
  String get resourceProfileExtendedDesc;

  /// No description provided for @processingProfile.
  ///
  /// In en, this message translates to:
  /// **'Processing profile'**
  String get processingProfile;

  /// No description provided for @processingProfileDesc.
  ///
  /// In en, this message translates to:
  /// **'Responsiveness and batch throughput'**
  String get processingProfileDesc;

  /// No description provided for @processingProfileResponsive.
  ///
  /// In en, this message translates to:
  /// **'Responsive'**
  String get processingProfileResponsive;

  /// No description provided for @processingProfileResponsiveDesc.
  ///
  /// In en, this message translates to:
  /// **'Yield often to keep the UI fluid'**
  String get processingProfileResponsiveDesc;

  /// No description provided for @processingProfileBalancedDesc.
  ///
  /// In en, this message translates to:
  /// **'General-purpose scheduling'**
  String get processingProfileBalancedDesc;

  /// No description provided for @processingProfileThroughput.
  ///
  /// In en, this message translates to:
  /// **'Throughput'**
  String get processingProfileThroughput;

  /// No description provided for @processingProfileThroughputDesc.
  ///
  /// In en, this message translates to:
  /// **'Larger batches for faster handoffs'**
  String get processingProfileThroughputDesc;

  /// No description provided for @limitInvalidValue.
  ///
  /// In en, this message translates to:
  /// **'Enter a non-negative integer'**
  String get limitInvalidValue;

  /// No description provided for @limitZeroDisables.
  ///
  /// In en, this message translates to:
  /// **'0 disables this limit'**
  String get limitZeroDisables;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @logCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} log} other{{count} logs}}'**
  String logCount(int count);

  /// No description provided for @warningCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} warning} other{{count} warnings}}'**
  String warningCount(int count);

  /// No description provided for @errorCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} error} other{{count} errors}}'**
  String errorCount(int count);

  /// No description provided for @filteredLogCount.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, one{{filtered} / {total} log} other{{filtered} / {total} logs}}'**
  String filteredLogCount(int filtered, int total);

  /// No description provided for @contentProcessingError.
  ///
  /// In en, this message translates to:
  /// **'Content processing error'**
  String get contentProcessingError;

  /// No description provided for @failedToLoadLogContent.
  ///
  /// In en, this message translates to:
  /// **'Failed to load log content'**
  String get failedToLoadLogContent;

  /// No description provided for @unknownContentProcessingError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error occurred while processing content'**
  String get unknownContentProcessingError;

  /// No description provided for @contentEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Content is empty'**
  String get contentEmptyError;

  /// No description provided for @contentExceedsSafeLimitsError.
  ///
  /// In en, this message translates to:
  /// **'Content exceeds the safe import limits'**
  String get contentExceedsSafeLimitsError;

  /// No description provided for @correlationIdShort.
  ///
  /// In en, this message translates to:
  /// **'Corr'**
  String get correlationIdShort;

  /// No description provided for @transactionIdShort.
  ///
  /// In en, this message translates to:
  /// **'Txn'**
  String get transactionIdShort;

  /// No description provided for @columnType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get columnType;

  /// No description provided for @columnTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get columnTime;

  /// No description provided for @columnMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get columnMessage;

  /// No description provided for @sortColumnAscending.
  ///
  /// In en, this message translates to:
  /// **'Sort by {column}, sorted ascending'**
  String sortColumnAscending(String column);

  /// No description provided for @sortColumnDescending.
  ///
  /// In en, this message translates to:
  /// **'Sort by {column}, sorted descending'**
  String sortColumnDescending(String column);

  /// No description provided for @sortColumnUnsorted.
  ///
  /// In en, this message translates to:
  /// **'Sort by {column}, not sorted'**
  String sortColumnUnsorted(String column);

  /// No description provided for @resizeColumn.
  ///
  /// In en, this message translates to:
  /// **'Resize {column} column'**
  String resizeColumn(String column);

  /// No description provided for @resumeLiveTail.
  ///
  /// In en, this message translates to:
  /// **'Resume live tail'**
  String get resumeLiveTail;

  /// No description provided for @pauseLiveTail.
  ///
  /// In en, this message translates to:
  /// **'Pause live tail'**
  String get pauseLiveTail;

  /// No description provided for @liveTailLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get liveTailLive;

  /// No description provided for @liveTailPaused.
  ///
  /// In en, this message translates to:
  /// **'PAUSED'**
  String get liveTailPaused;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @filterByType.
  ///
  /// In en, this message translates to:
  /// **'Filter by type {type}'**
  String filterByType(String type);

  /// No description provided for @httpStatus.
  ///
  /// In en, this message translates to:
  /// **'HTTP status {code}'**
  String httpStatus(int code);

  /// No description provided for @composerBodyNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get composerBodyNone;

  /// No description provided for @composerBodyText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get composerBodyText;

  /// No description provided for @composerBodyForm.
  ///
  /// In en, this message translates to:
  /// **'Form'**
  String get composerBodyForm;

  /// No description provided for @composerBodyMultipart.
  ///
  /// In en, this message translates to:
  /// **'Multipart'**
  String get composerBodyMultipart;

  /// No description provided for @jsonViewer.
  ///
  /// In en, this message translates to:
  /// **'JSON Viewer'**
  String get jsonViewer;

  /// No description provided for @detail.
  ///
  /// In en, this message translates to:
  /// **'Detail'**
  String get detail;

  /// No description provided for @copyKey.
  ///
  /// In en, this message translates to:
  /// **'Copy {key}'**
  String copyKey(String key);

  /// No description provided for @copyToClipboardFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to copy to clipboard'**
  String get copyToClipboardFailed;

  /// No description provided for @pluginErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Plugin Error: {pluginId}'**
  String pluginErrorTitle(String pluginId);

  /// No description provided for @pluginRenderFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to render plugin screen'**
  String get pluginRenderFailed;

  /// No description provided for @stackTrace.
  ///
  /// In en, this message translates to:
  /// **'Stack Trace'**
  String get stackTrace;

  /// No description provided for @resizeDivider.
  ///
  /// In en, this message translates to:
  /// **'Resize divider'**
  String get resizeDivider;

  /// No description provided for @sessionLogsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load session logs'**
  String get sessionLogsLoadFailed;

  /// No description provided for @dailySessionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load sessions'**
  String get dailySessionsLoadFailed;

  /// No description provided for @dailySessionsClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear sessions'**
  String get dailySessionsClearFailed;

  /// No description provided for @exception.
  ///
  /// In en, this message translates to:
  /// **'Exception'**
  String get exception;

  /// No description provided for @settingsLogging.
  ///
  /// In en, this message translates to:
  /// **'Logging'**
  String get settingsLogging;

  /// No description provided for @panelButtons.
  ///
  /// In en, this message translates to:
  /// **'Panel buttons'**
  String get panelButtons;

  /// No description provided for @importLogs.
  ///
  /// In en, this message translates to:
  /// **'Import logs'**
  String get importLogs;

  /// No description provided for @importLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Open a saved log file or pasted logs in the viewer'**
  String get importLogsDesc;

  /// No description provided for @recordedLogTypes.
  ///
  /// In en, this message translates to:
  /// **'Recorded log types'**
  String get recordedLogTypes;

  /// No description provided for @recordedLogTypesDesc.
  ///
  /// In en, this message translates to:
  /// **'Turned-off types are not recorded'**
  String get recordedLogTypesDesc;

  /// No description provided for @clearHistoryConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear log history?'**
  String get clearHistoryConfirmTitle;

  /// No description provided for @clearHistoryConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'All logs will be removed. Share them first if you still need them.'**
  String get clearHistoryConfirmMessage;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed'**
  String get exportFailed;

  /// No description provided for @exportFormatJsonHint.
  ///
  /// In en, this message translates to:
  /// **'Opens again in Import logs'**
  String get exportFormatJsonHint;

  /// No description provided for @exportFormatTextHint.
  ///
  /// In en, this message translates to:
  /// **'Plain text for reading and chats'**
  String get exportFormatTextHint;

  /// No description provided for @exportFormatMarkdownHint.
  ///
  /// In en, this message translates to:
  /// **'Formatted for issues and pull requests'**
  String get exportFormatMarkdownHint;

  /// No description provided for @exportFormatCsvHint.
  ///
  /// In en, this message translates to:
  /// **'A table for spreadsheets'**
  String get exportFormatCsvHint;

  /// No description provided for @exportFormatHarHint.
  ///
  /// In en, this message translates to:
  /// **'HTTP requests only, for browser DevTools and Postman'**
  String get exportFormatHarHint;

  /// No description provided for @noLogsYet.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get noLogsYet;

  /// No description provided for @noLogsYetHint.
  ///
  /// In en, this message translates to:
  /// **'Logs appear here while the app runs'**
  String get noLogsYetHint;

  /// No description provided for @noMatchingLogs.
  ///
  /// In en, this message translates to:
  /// **'No matching logs'**
  String get noMatchingLogs;

  /// No description provided for @noSavedSessions.
  ///
  /// In en, this message translates to:
  /// **'No saved sessions'**
  String get noSavedSessions;

  /// No description provided for @noSavedSessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Sessions appear here once logs are saved to files'**
  String get noSavedSessionsHint;

  /// No description provided for @exportLogs.
  ///
  /// In en, this message translates to:
  /// **'Export logs'**
  String get exportLogs;

  /// No description provided for @exportLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Download the logs as a file or copy a summary'**
  String get exportLogsDesc;

  /// No description provided for @searchModeHighlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get searchModeHighlight;

  /// No description provided for @searchModeFilter.
  ///
  /// In en, this message translates to:
  /// **'Hide others'**
  String get searchModeFilter;

  /// No description provided for @composerCustomMethod.
  ///
  /// In en, this message translates to:
  /// **'Custom method'**
  String get composerCustomMethod;

  /// No description provided for @composerCustomMethodMenu.
  ///
  /// In en, this message translates to:
  /// **'Custom method…'**
  String get composerCustomMethodMenu;

  /// No description provided for @composerCustomMethodInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter one word without spaces, like SEARCH'**
  String get composerCustomMethodInvalid;

  /// No description provided for @composerBodyWithheld.
  ///
  /// In en, this message translates to:
  /// **'The body was redacted in the log and wasn\'t copied. Enter it again before sending.'**
  String get composerBodyWithheld;

  /// No description provided for @composerHeadersWithheld.
  ///
  /// In en, this message translates to:
  /// **'Redacted headers weren\'t copied: {names}'**
  String composerHeadersWithheld(String names);

  /// No description provided for @allLaunches.
  ///
  /// In en, this message translates to:
  /// **'All launches'**
  String get allLaunches;

  /// No description provided for @unknownLaunch.
  ///
  /// In en, this message translates to:
  /// **'Unknown launch'**
  String get unknownLaunch;

  /// No description provided for @lastLaunch.
  ///
  /// In en, this message translates to:
  /// **'Last launch'**
  String get lastLaunch;

  /// No description provided for @launchEndNotResponding.
  ///
  /// In en, this message translates to:
  /// **'Stopped responding (ANR)'**
  String get launchEndNotResponding;

  /// No description provided for @launchEndWatchdog.
  ///
  /// In en, this message translates to:
  /// **'Stopped by the system watchdog'**
  String get launchEndWatchdog;

  /// No description provided for @launchEndCrash.
  ///
  /// In en, this message translates to:
  /// **'Crashed'**
  String get launchEndCrash;

  /// No description provided for @launchEndNativeCrash.
  ///
  /// In en, this message translates to:
  /// **'Crashed in native code'**
  String get launchEndNativeCrash;

  /// No description provided for @launchEndLowMemory.
  ///
  /// In en, this message translates to:
  /// **'Killed: low memory'**
  String get launchEndLowMemory;

  /// No description provided for @launchEndKilled.
  ///
  /// In en, this message translates to:
  /// **'Killed by the system'**
  String get launchEndKilled;

  /// No description provided for @launchLogsMissing.
  ///
  /// In en, this message translates to:
  /// **'The logs of this launch are no longer stored'**
  String get launchLogsMissing;

  /// No description provided for @openLogViewerWithNewErrors.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Open the log viewer, {count} new error} other{Open the log viewer, {count} new errors}}'**
  String openLogViewerWithNewErrors(int count);

  /// No description provided for @errorSummary.
  ///
  /// In en, this message translates to:
  /// **'Error summary'**
  String get errorSummary;

  /// No description provided for @errorSummaryDesc.
  ///
  /// In en, this message translates to:
  /// **'Errors grouped by cause, with counts'**
  String get errorSummaryDesc;

  /// No description provided for @errorFirstSeen.
  ///
  /// In en, this message translates to:
  /// **'First: {time}'**
  String errorFirstSeen(String time);

  /// No description provided for @errorLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last: {time}'**
  String errorLastSeen(String time);

  /// No description provided for @noErrors.
  ///
  /// In en, this message translates to:
  /// **'No errors'**
  String get noErrors;

  /// No description provided for @noErrorsHint.
  ///
  /// In en, this message translates to:
  /// **'Errors in the logs show up here, grouped by cause'**
  String get noErrorsHint;

  /// No description provided for @newLogs.
  ///
  /// In en, this message translates to:
  /// **'New logs'**
  String get newLogs;

  /// No description provided for @scrollToTop.
  ///
  /// In en, this message translates to:
  /// **'Scroll to top'**
  String get scrollToTop;

  /// No description provided for @scrollToBottom.
  ///
  /// In en, this message translates to:
  /// **'Scroll to bottom'**
  String get scrollToBottom;

  /// No description provided for @errorPosition.
  ///
  /// In en, this message translates to:
  /// **'Error {position} of {total}'**
  String errorPosition(int position, int total);

  /// No description provided for @slowCall.
  ///
  /// In en, this message translates to:
  /// **'Slow: {duration}'**
  String slowCall(String duration);

  /// No description provided for @timeGapMinutesSeconds.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min {seconds} sec gap'**
  String timeGapMinutesSeconds(int minutes, int seconds);

  /// No description provided for @timeGapHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min gap'**
  String timeGapHoursMinutes(int hours, int minutes);

  /// No description provided for @timeGapDays.
  ///
  /// In en, this message translates to:
  /// **'{count} d gap'**
  String timeGapDays(int count);

  /// No description provided for @timeGapDaysHours.
  ///
  /// In en, this message translates to:
  /// **'{days} d {hours} h gap'**
  String timeGapDaysHours(int days, int hours);

  /// No description provided for @networkRules.
  ///
  /// In en, this message translates to:
  /// **'Network rules'**
  String get networkRules;

  /// No description provided for @networkRuleOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get networkRuleOffline;

  /// No description provided for @networkRuleSlow.
  ///
  /// In en, this message translates to:
  /// **'Slow network'**
  String get networkRuleSlow;

  /// No description provided for @networkRuleDelaySummary.
  ///
  /// In en, this message translates to:
  /// **'Delays by {duration}'**
  String networkRuleDelaySummary(String duration);

  /// No description provided for @networkRuleNoConnectionSummary.
  ///
  /// In en, this message translates to:
  /// **'Fails: no connection'**
  String get networkRuleNoConnectionSummary;

  /// No description provided for @networkRuleTimeoutSummary.
  ///
  /// In en, this message translates to:
  /// **'Fails: timeout'**
  String get networkRuleTimeoutSummary;

  /// No description provided for @networkRuleRespondSummary.
  ///
  /// In en, this message translates to:
  /// **'Responds with {status}'**
  String networkRuleRespondSummary(int status);

  /// No description provided for @networkRuleCalls.
  ///
  /// In en, this message translates to:
  /// **'Changed calls: {count}'**
  String networkRuleCalls(int count);

  /// No description provided for @networkRuleRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove rule'**
  String get networkRuleRemove;

  /// No description provided for @networkRulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No other rules'**
  String get networkRulesEmpty;

  /// No description provided for @networkRulesSetup.
  ///
  /// In en, this message translates to:
  /// **'No client applies network rules yet. Add one of these lines to your client setup:'**
  String get networkRulesSetup;

  /// No description provided for @networkRuleMock.
  ///
  /// In en, this message translates to:
  /// **'Mock this request'**
  String get networkRuleMock;

  /// No description provided for @networkRuleNew.
  ///
  /// In en, this message translates to:
  /// **'New rule'**
  String get networkRuleNew;

  /// No description provided for @networkRuleEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get networkRuleEdit;

  /// No description provided for @networkRuleSave.
  ///
  /// In en, this message translates to:
  /// **'Save rule'**
  String get networkRuleSave;

  /// No description provided for @networkRuleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get networkRuleName;

  /// No description provided for @networkRuleHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get networkRuleHost;

  /// No description provided for @networkRuleAnyHint.
  ///
  /// In en, this message translates to:
  /// **'Empty matches any'**
  String get networkRuleAnyHint;

  /// No description provided for @networkRuleOperation.
  ///
  /// In en, this message translates to:
  /// **'GraphQL operation'**
  String get networkRuleOperation;

  /// No description provided for @networkRuleCallLimit.
  ///
  /// In en, this message translates to:
  /// **'Call limit'**
  String get networkRuleCallLimit;

  /// No description provided for @networkRuleRespond.
  ///
  /// In en, this message translates to:
  /// **'Respond'**
  String get networkRuleRespond;

  /// No description provided for @networkRuleDelay.
  ///
  /// In en, this message translates to:
  /// **'Delay'**
  String get networkRuleDelay;

  /// No description provided for @networkRuleFail.
  ///
  /// In en, this message translates to:
  /// **'Fail'**
  String get networkRuleFail;

  /// No description provided for @networkRuleStatus.
  ///
  /// In en, this message translates to:
  /// **'Status code'**
  String get networkRuleStatus;

  /// No description provided for @networkRuleDelayMs.
  ///
  /// In en, this message translates to:
  /// **'Delay, ms'**
  String get networkRuleDelayMs;

  /// No description provided for @networkRuleHeadersHint.
  ///
  /// In en, this message translates to:
  /// **'Name: value, one per line'**
  String get networkRuleHeadersHint;

  /// No description provided for @networkRuleStatusError.
  ///
  /// In en, this message translates to:
  /// **'Enter a status from 100 to 599'**
  String get networkRuleStatusError;

  /// No description provided for @networkRuleDelayError.
  ///
  /// In en, this message translates to:
  /// **'Enter a delay from 0 to 60000 ms'**
  String get networkRuleDelayError;

  /// No description provided for @networkRuleCallLimitError.
  ///
  /// In en, this message translates to:
  /// **'Enter 1 or more, or leave empty'**
  String get networkRuleCallLimitError;

  /// No description provided for @networkRuleHeadersError.
  ///
  /// In en, this message translates to:
  /// **'Write each header as Name: value'**
  String get networkRuleHeadersError;

  /// No description provided for @networkRuleMaskedValues.
  ///
  /// In en, this message translates to:
  /// **'Masked values to fill in'**
  String get networkRuleMaskedValues;

  /// No description provided for @networkRuleMaskedError.
  ///
  /// In en, this message translates to:
  /// **'Fill in the masked values or keep them as text'**
  String get networkRuleMaskedError;

  /// No description provided for @networkRuleKeepMasked.
  ///
  /// In en, this message translates to:
  /// **'Keep as text'**
  String get networkRuleKeepMasked;

  /// No description provided for @networkRuleDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get networkRuleDiscardTitle;

  /// No description provided for @networkRuleDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get networkRuleDiscard;

  /// No description provided for @networkRuleKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get networkRuleKeepEditing;

  /// No description provided for @activeChanges.
  ///
  /// In en, this message translates to:
  /// **'Active changes: {names}'**
  String activeChanges(String names);

  /// No description provided for @activeChangesMore.
  ///
  /// In en, this message translates to:
  /// **'Active changes: {names} and {count} more'**
  String activeChangesMore(String names, int count);

  /// No description provided for @resetFailed.
  ///
  /// In en, this message translates to:
  /// **'Some changes could not be reset'**
  String get resetFailed;

  /// No description provided for @tools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get tools;

  /// No description provided for @toolsDesc.
  ///
  /// In en, this message translates to:
  /// **'Change network and app behavior while testing'**
  String get toolsDesc;

  /// No description provided for @launches.
  ///
  /// In en, this message translates to:
  /// **'Launches'**
  String get launches;

  /// No description provided for @networkRulePin.
  ///
  /// In en, this message translates to:
  /// **'Keep after restart'**
  String get networkRulePin;

  /// No description provided for @networkRulePinUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This response cannot be kept after a restart'**
  String get networkRulePinUnavailable;

  /// No description provided for @networkRulePinSaved.
  ///
  /// In en, this message translates to:
  /// **'The response text is saved on this device as typed'**
  String get networkRulePinSaved;

  /// No description provided for @networkRulePinFailed.
  ///
  /// In en, this message translates to:
  /// **'The change could not be saved'**
  String get networkRulePinFailed;

  /// No description provided for @resetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all'**
  String get resetAll;

  /// No description provided for @networkRulePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get networkRulePause;

  /// No description provided for @networkRulePauseSummary.
  ///
  /// In en, this message translates to:
  /// **'Pauses the request'**
  String get networkRulePauseSummary;

  /// No description provided for @pausedRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Paused request'**
  String get pausedRequestTitle;

  /// No description provided for @pausedRequestsCount.
  ///
  /// In en, this message translates to:
  /// **'Paused requests: {count}'**
  String pausedRequestsCount(int count);

  /// No description provided for @pausedRequestContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get pausedRequestContinue;

  /// No description provided for @pausedRequestTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'Continues unchanged in {seconds} s'**
  String pausedRequestTimeLeft(int seconds);

  /// No description provided for @pausedRequestLiveValues.
  ///
  /// In en, this message translates to:
  /// **'Real values are shown. They stay in memory.'**
  String get pausedRequestLiveValues;

  /// No description provided for @pausedRequestBodyLocked.
  ///
  /// In en, this message translates to:
  /// **'This body can\'t be edited and is sent unchanged.'**
  String get pausedRequestBodyLocked;

  /// No description provided for @pausedRequestReleased.
  ///
  /// In en, this message translates to:
  /// **'No request is waiting here'**
  String get pausedRequestReleased;

  /// No description provided for @pausedRequestUrlError.
  ///
  /// In en, this message translates to:
  /// **'Enter a full http or https URL'**
  String get pausedRequestUrlError;

  /// No description provided for @pausedRequestMethodError.
  ///
  /// In en, this message translates to:
  /// **'Enter a method without spaces'**
  String get pausedRequestMethodError;

  /// No description provided for @mockedByIspect.
  ///
  /// In en, this message translates to:
  /// **'Mocked by ISpect'**
  String get mockedByIspect;

  /// No description provided for @failedByIspect.
  ///
  /// In en, this message translates to:
  /// **'Failed by ISpect'**
  String get failedByIspect;

  /// No description provided for @delayedByIspect.
  ///
  /// In en, this message translates to:
  /// **'Delayed by ISpect'**
  String get delayedByIspect;

  /// No description provided for @networkRuleAnyRequest.
  ///
  /// In en, this message translates to:
  /// **'Any request'**
  String get networkRuleAnyRequest;

  /// No description provided for @requestFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get requestFailed;

  /// No description provided for @timelineSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get timelineSuccess;

  /// No description provided for @timelineEmpty.
  ///
  /// In en, this message translates to:
  /// **'No requests to show'**
  String get timelineEmpty;

  /// No description provided for @timelineEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Requests, database entries, WebSocket and SSE messages and app errors appear here in time order.'**
  String get timelineEmptyHint;

  /// No description provided for @timelineRowSemantics.
  ///
  /// In en, this message translates to:
  /// **'{method} {path}, {status}, starts at {offset}, duration {duration}'**
  String timelineRowSemantics(
    String method,
    String path,
    String status,
    String offset,
    String duration,
  );

  /// No description provided for @frequentCalls.
  ///
  /// In en, this message translates to:
  /// **'Frequent calls'**
  String get frequentCalls;

  /// No description provided for @frequentCallsCount.
  ///
  /// In en, this message translates to:
  /// **'Calls: {count} within {duration}'**
  String frequentCallsCount(int count, String duration);

  /// No description provided for @frequentCallsScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen: {screen}'**
  String frequentCallsScreen(String screen);

  /// No description provided for @frequentCallsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all requests'**
  String get frequentCallsShowAll;

  /// No description provided for @logsViewList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get logsViewList;

  /// No description provided for @logsViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get logsViewTimeline;

  /// No description provided for @logsViewSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get logsViewSteps;

  /// No description provided for @logsViewCurrent.
  ///
  /// In en, this message translates to:
  /// **'View: {view}'**
  String logsViewCurrent(String view);

  /// No description provided for @stepCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} step} other{{count} steps}}'**
  String stepCount(int count);

  /// No description provided for @stepsCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy as Markdown'**
  String get stepsCopyMarkdown;

  /// No description provided for @stepsTapsOff.
  ///
  /// In en, this message translates to:
  /// **'Taps are not recorded'**
  String get stepsTapsOff;

  /// No description provided for @stepsTapsOffHint.
  ///
  /// In en, this message translates to:
  /// **'Screens and failures still show here. To record taps, add this to your ISpect options.'**
  String get stepsTapsOffHint;

  /// No description provided for @stepsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No steps yet'**
  String get stepsEmpty;

  /// No description provided for @stepsEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Steps appear as the app is used.'**
  String get stepsEmptyHint;

  /// No description provided for @bugReport.
  ///
  /// In en, this message translates to:
  /// **'Report a bug'**
  String get bugReport;

  /// No description provided for @bugReportWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'What went wrong?'**
  String get bugReportWhatHappened;

  /// No description provided for @bugReportWhatHappenedRequired.
  ///
  /// In en, this message translates to:
  /// **'Describe what went wrong'**
  String get bugReportWhatHappenedRequired;

  /// No description provided for @bugReportProblemRequired.
  ///
  /// In en, this message translates to:
  /// **'Describe the problem or add a screenshot'**
  String get bugReportProblemRequired;

  /// No description provided for @bugReportExpected.
  ///
  /// In en, this message translates to:
  /// **'What did you expect?'**
  String get bugReportExpected;

  /// No description provided for @bugReportOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get bugReportOptional;

  /// No description provided for @bugReportWindow.
  ///
  /// In en, this message translates to:
  /// **'Time window'**
  String get bugReportWindow;

  /// No description provided for @bugReportWindowMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String bugReportWindowMinutes(int count);

  /// No description provided for @bugReportWindowSession.
  ///
  /// In en, this message translates to:
  /// **'Whole session'**
  String get bugReportWindowSession;

  /// No description provided for @bugReportIncluded.
  ///
  /// In en, this message translates to:
  /// **'What is included'**
  String get bugReportIncluded;

  /// No description provided for @bugReportRequestCount.
  ///
  /// In en, this message translates to:
  /// **'Requests: {count}'**
  String bugReportRequestCount(int count);

  /// No description provided for @bugReportStepCount.
  ///
  /// In en, this message translates to:
  /// **'Steps: {count}'**
  String bugReportStepCount(int count);

  /// No description provided for @bugReportNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No log entries in this time window.'**
  String get bugReportNoEntries;

  /// No description provided for @bugReportLongerWindow.
  ///
  /// In en, this message translates to:
  /// **'Use a longer window'**
  String get bugReportLongerWindow;

  /// No description provided for @bugReportNoMetadata.
  ///
  /// In en, this message translates to:
  /// **'No device or app details are set up. To add them, use:'**
  String get bugReportNoMetadata;

  /// No description provided for @bugReportMetadataFailed.
  ///
  /// In en, this message translates to:
  /// **'Device and app details could not be read.'**
  String get bugReportMetadataFailed;

  /// No description provided for @bugReportMasked.
  ///
  /// In en, this message translates to:
  /// **'Values ISpect knows as sensitive are masked.'**
  String get bugReportMasked;

  /// No description provided for @bugReportTextAsWritten.
  ///
  /// In en, this message translates to:
  /// **'Your text is sent as written, except such values.'**
  String get bugReportTextAsWritten;

  /// No description provided for @bugReportShareSetup.
  ///
  /// In en, this message translates to:
  /// **'To send the report from here, add this to your ISpect options.'**
  String get bugReportShareSetup;

  /// No description provided for @bugReportSave.
  ///
  /// In en, this message translates to:
  /// **'Save file'**
  String get bugReportSave;

  /// No description provided for @bugReportSending.
  ///
  /// In en, this message translates to:
  /// **'Preparing the report'**
  String get bugReportSending;

  /// No description provided for @bugReportFailed.
  ///
  /// In en, this message translates to:
  /// **'The report was not exported. Your text is kept. Try again or choose a shorter time window.'**
  String get bugReportFailed;

  /// No description provided for @bugReportSent.
  ///
  /// In en, this message translates to:
  /// **'Report sent'**
  String get bugReportSent;

  /// No description provided for @bugReportSaved.
  ///
  /// In en, this message translates to:
  /// **'Report saved: {path}'**
  String bugReportSaved(String path);

  /// No description provided for @sessionFile.
  ///
  /// In en, this message translates to:
  /// **'Session file'**
  String get sessionFile;

  /// No description provided for @sessionReport.
  ///
  /// In en, this message translates to:
  /// **'Bug report'**
  String get sessionReport;

  /// No description provided for @sessionContext.
  ///
  /// In en, this message translates to:
  /// **'When and where'**
  String get sessionContext;

  /// No description provided for @bugReportChanges.
  ///
  /// In en, this message translates to:
  /// **'Changed with ISpect'**
  String get bugReportChanges;

  /// No description provided for @sessionOpenLogs.
  ///
  /// In en, this message translates to:
  /// **'Open all logs'**
  String get sessionOpenLogs;

  /// No description provided for @sessionLoading.
  ///
  /// In en, this message translates to:
  /// **'Opening the file'**
  String get sessionLoading;

  /// No description provided for @sessionInvalid.
  ///
  /// In en, this message translates to:
  /// **'This file could not be read as a session.'**
  String get sessionInvalid;

  /// No description provided for @sessionEmpty.
  ///
  /// In en, this message translates to:
  /// **'The session has no log entries.'**
  String get sessionEmpty;

  /// No description provided for @sessionSkippedEntries.
  ///
  /// In en, this message translates to:
  /// **'Entries skipped: {count}'**
  String sessionSkippedEntries(int count);

  /// No description provided for @sessionTruncated.
  ///
  /// In en, this message translates to:
  /// **'The file is incomplete: a size limit cut part of it.'**
  String get sessionTruncated;

  /// No description provided for @bugReportAddScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Add screenshot'**
  String get bugReportAddScreenshot;

  /// No description provided for @bugReportScreenshotCovered.
  ///
  /// In en, this message translates to:
  /// **'Text and pictures are covered. Check the screenshot before you send it.'**
  String get bugReportScreenshotCovered;

  /// No description provided for @bugReportCapturing.
  ///
  /// In en, this message translates to:
  /// **'Capturing the screen'**
  String get bugReportCapturing;

  /// No description provided for @bugReportScreenshotUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This screen could not be captured.'**
  String get bugReportScreenshotUnavailable;

  /// No description provided for @bugReportRemoveScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get bugReportRemoveScreenshot;

  /// No description provided for @bugReportUseCurrentScreen.
  ///
  /// In en, this message translates to:
  /// **'Use current screen'**
  String get bugReportUseCurrentScreen;

  /// No description provided for @bugReportEditScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get bugReportEditScreenshot;

  /// No description provided for @screenshotEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit screenshot'**
  String get screenshotEditorTitle;

  /// No description provided for @screenshotEditorDraw.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get screenshotEditorDraw;

  /// No description provided for @screenshotEditorHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get screenshotEditorHide;

  /// No description provided for @screenshotEditorUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get screenshotEditorUndo;

  /// No description provided for @screenshotEditorDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get screenshotEditorDone;

  /// No description provided for @screenshotEditorAddArea.
  ///
  /// In en, this message translates to:
  /// **'Add hidden area'**
  String get screenshotEditorAddArea;

  /// No description provided for @screenshotEditorArea.
  ///
  /// In en, this message translates to:
  /// **'Hidden area {number}'**
  String screenshotEditorArea(int number);

  /// No description provided for @screenshotEditorMoveLeft.
  ///
  /// In en, this message translates to:
  /// **'Move left'**
  String get screenshotEditorMoveLeft;

  /// No description provided for @screenshotEditorMoveRight.
  ///
  /// In en, this message translates to:
  /// **'Move right'**
  String get screenshotEditorMoveRight;

  /// No description provided for @screenshotEditorMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get screenshotEditorMoveUp;

  /// No description provided for @screenshotEditorMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get screenshotEditorMoveDown;

  /// No description provided for @screenshotEditorWider.
  ///
  /// In en, this message translates to:
  /// **'Make wider'**
  String get screenshotEditorWider;

  /// No description provided for @screenshotEditorNarrower.
  ///
  /// In en, this message translates to:
  /// **'Make narrower'**
  String get screenshotEditorNarrower;

  /// No description provided for @screenshotEditorTaller.
  ///
  /// In en, this message translates to:
  /// **'Make taller'**
  String get screenshotEditorTaller;

  /// No description provided for @screenshotEditorShorter.
  ///
  /// In en, this message translates to:
  /// **'Make shorter'**
  String get screenshotEditorShorter;

  /// No description provided for @screenshotEditorFailed.
  ///
  /// In en, this message translates to:
  /// **'The changes could not be saved.'**
  String get screenshotEditorFailed;

  /// No description provided for @screenshotEditorDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard the changes?'**
  String get screenshotEditorDiscardTitle;

  /// No description provided for @reportScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Screenshot'**
  String get reportScreenshot;

  /// No description provided for @reportImageInvalid.
  ///
  /// In en, this message translates to:
  /// **'This picture could not be shown.'**
  String get reportImageInvalid;

  /// No description provided for @reportImageZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get reportImageZoomIn;

  /// No description provided for @reportImageZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get reportImageZoomOut;

  /// No description provided for @replayTitle.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get replayTitle;

  /// No description provided for @replayPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get replayPlay;

  /// No description provided for @replayPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get replayPause;

  /// No description provided for @replayPreviousStep.
  ///
  /// In en, this message translates to:
  /// **'Previous step'**
  String get replayPreviousStep;

  /// No description provided for @replayNextStep.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get replayNextStep;

  /// No description provided for @replayFrameValue.
  ///
  /// In en, this message translates to:
  /// **'{time}, frame {index} of {count}'**
  String replayFrameValue(String time, int index, int count);

  /// No description provided for @replayShowMoment.
  ///
  /// In en, this message translates to:
  /// **'Show this moment'**
  String get replayShowMoment;

  /// No description provided for @sessionSkippedImages.
  ///
  /// In en, this message translates to:
  /// **'Pictures left out: {count}'**
  String sessionSkippedImages(int count);

  /// No description provided for @sessionReportUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The bug report in this file could not be read.'**
  String get sessionReportUnreadable;

  /// No description provided for @displayOverrides.
  ///
  /// In en, this message translates to:
  /// **'Display overrides'**
  String get displayOverrides;

  /// No description provided for @displayAppBehind.
  ///
  /// In en, this message translates to:
  /// **'Changes apply at once to the app behind this screen'**
  String get displayAppBehind;

  /// No description provided for @displayTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get displayTextSize;

  /// No description provided for @displayTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get displayTheme;

  /// No description provided for @displayDirection.
  ///
  /// In en, this message translates to:
  /// **'Text direction'**
  String get displayDirection;

  /// No description provided for @displayBoldText.
  ///
  /// In en, this message translates to:
  /// **'Bold text'**
  String get displayBoldText;

  /// No description provided for @displayReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced motion'**
  String get displayReducedMotion;

  /// No description provided for @displayDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get displayDefault;

  /// No description provided for @displayLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get displayLight;

  /// No description provided for @displayDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get displayDark;

  /// No description provided for @displayLeftToRight.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get displayLeftToRight;

  /// No description provided for @displayRightToLeft.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get displayRightToLeft;

  /// No description provided for @displayOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get displayOn;

  /// No description provided for @displayOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get displayOff;

  /// No description provided for @displayNoDarkTheme.
  ///
  /// In en, this message translates to:
  /// **'This app has no dark theme, so its Material colors stay light'**
  String get displayNoDarkTheme;

  /// No description provided for @displayReducedMotionHint.
  ///
  /// In en, this message translates to:
  /// **'Only affects animations that check this setting'**
  String get displayReducedMotionHint;

  /// No description provided for @controls.
  ///
  /// In en, this message translates to:
  /// **'Controls'**
  String get controls;

  /// No description provided for @controlRun.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get controlRun;

  /// No description provided for @controlReadFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not read this value'**
  String get controlReadFailed;

  /// No description provided for @controlWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not change this value'**
  String get controlWriteFailed;

  /// No description provided for @controlRunFailed.
  ///
  /// In en, this message translates to:
  /// **'The action failed'**
  String get controlRunFailed;

  /// No description provided for @controlDecrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get controlDecrease;

  /// No description provided for @controlIncrease.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get controlIncrease;

  /// No description provided for @controlEnterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get controlEnterNumber;

  /// No description provided for @controlRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {min} to {max}'**
  String controlRange(String min, String max);

  /// No description provided for @controlMin.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of at least {min}'**
  String controlMin(String min);

  /// No description provided for @controlMax.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of at most {max}'**
  String controlMax(String max);

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only'**
  String get storageReadOnly;

  /// No description provided for @storageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the keys'**
  String get storageLoadFailed;

  /// No description provided for @storageTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get storageTryAgain;

  /// No description provided for @storageNoKeys.
  ///
  /// In en, this message translates to:
  /// **'No keys'**
  String get storageNoKeys;

  /// No description provided for @storageValuesHidden.
  ///
  /// In en, this message translates to:
  /// **'Values are hidden'**
  String get storageValuesHidden;

  /// No description provided for @storageNoValue.
  ///
  /// In en, this message translates to:
  /// **'This key has no value'**
  String get storageNoValue;

  /// No description provided for @storageValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get storageValue;

  /// No description provided for @storageEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get storageEdit;

  /// No description provided for @storageSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get storageSave;

  /// No description provided for @storageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get storageDelete;

  /// No description provided for @storageDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not delete this value'**
  String get storageDeleteFailed;

  /// No description provided for @storageMasked.
  ///
  /// In en, this message translates to:
  /// **'The value is masked. Saving replaces it.'**
  String get storageMasked;

  /// No description provided for @storageTruncated.
  ///
  /// In en, this message translates to:
  /// **'Only the first 20,000 characters are shown'**
  String get storageTruncated;

  /// No description provided for @storageEnterList.
  ///
  /// In en, this message translates to:
  /// **'Enter a JSON list of texts'**
  String get storageEnterList;

  /// No description provided for @storageDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted {key}'**
  String storageDeleted(String key);

  /// No description provided for @storageDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {key}?'**
  String storageDeleteTitle(String key);

  /// No description provided for @storageDeleteHidden.
  ///
  /// In en, this message translates to:
  /// **'This value is hidden, so this cannot be undone.'**
  String get storageDeleteHidden;

  /// No description provided for @storageEntryChanged.
  ///
  /// In en, this message translates to:
  /// **'{storage}: {key} changed'**
  String storageEntryChanged(String storage, String key);

  /// No description provided for @storageEntryDeleted.
  ///
  /// In en, this message translates to:
  /// **'{storage}: {key} deleted'**
  String storageEntryDeleted(String storage, String key);

  /// No description provided for @links.
  ///
  /// In en, this message translates to:
  /// **'Links'**
  String get links;

  /// No description provided for @linksField.
  ///
  /// In en, this message translates to:
  /// **'Link or path'**
  String get linksField;

  /// No description provided for @linksInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a full link or a path that starts with /'**
  String get linksInvalid;

  /// No description provided for @linksFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not open this link'**
  String get linksFailed;

  /// No description provided for @linksRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent links'**
  String get linksRecent;

  /// No description provided for @linksClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get linksClear;

  /// No description provided for @nativeLogLogDesc.
  ///
  /// In en, this message translates to:
  /// **'What native code of the app logs'**
  String get nativeLogLogDesc;

  /// No description provided for @nativeLogs.
  ///
  /// In en, this message translates to:
  /// **'Native logs'**
  String get nativeLogs;

  /// No description provided for @nativeLogsDesc.
  ///
  /// In en, this message translates to:
  /// **'Adds what native code writes to the log'**
  String get nativeLogsDesc;

  /// No description provided for @nativeLogsStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Native logs could not be turned on'**
  String get nativeLogsStartFailed;

  /// No description provided for @readSystemLog.
  ///
  /// In en, this message translates to:
  /// **'Read system log'**
  String get readSystemLog;

  /// No description provided for @systemLogAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new entries} one{{count} entry added} other{{count} entries added}}'**
  String systemLogAdded(int count);

  /// No description provided for @systemLogReadFailed.
  ///
  /// In en, this message translates to:
  /// **'The system log could not be read'**
  String get systemLogReadFailed;

  /// No description provided for @durationMilliseconds.
  ///
  /// In en, this message translates to:
  /// **'{count} ms'**
  String durationMilliseconds(int count);

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String durationSeconds(String seconds);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String durationMinutes(int count);

  /// No description provided for @durationMinutesSeconds.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min {seconds} s'**
  String durationMinutesSeconds(int minutes, int seconds);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String durationHours(int count);

  /// No description provided for @durationHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String durationHoursMinutes(int hours, int minutes);

  /// No description provided for @screenCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} screen} other{{count} screens}}'**
  String screenCount(int count);

  /// No description provided for @stepsUnnamedScreen.
  ///
  /// In en, this message translates to:
  /// **'Unnamed screen'**
  String get stepsUnnamedScreen;

  /// No description provided for @timelineConnectionState.
  ///
  /// In en, this message translates to:
  /// **'{state, select, connecting{Connecting} open{Open} closing{Closing} closed{Closed} reconnecting{Reconnecting} other{{state}}}'**
  String timelineConnectionState(String state);

  /// No description provided for @timelineIdle.
  ///
  /// In en, this message translates to:
  /// **'{duration} pause'**
  String timelineIdle(String duration);

  /// No description provided for @timelineDataAfter.
  ///
  /// In en, this message translates to:
  /// **'data in {duration}'**
  String timelineDataAfter(String duration);

  /// No description provided for @timelineSlowest.
  ///
  /// In en, this message translates to:
  /// **'slowest request'**
  String get timelineSlowest;

  /// No description provided for @timelineMessageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} message} other{{count} messages}}'**
  String timelineMessageCount(int count);

  /// No description provided for @timelineEventCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} event} other{{count} events}}'**
  String timelineEventCount(int count);

  /// No description provided for @networkRuleRemoved.
  ///
  /// In en, this message translates to:
  /// **'Rule removed'**
  String get networkRuleRemoved;

  /// No description provided for @networkRulesWereReset.
  ///
  /// In en, this message translates to:
  /// **'Rules reset'**
  String get networkRulesWereReset;

  /// No description provided for @networkRulesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'A rule can answer, delay, fail or pause the requests it matches.'**
  String get networkRulesEmptyHint;

  /// No description provided for @networkRuleMatchGroup.
  ///
  /// In en, this message translates to:
  /// **'Which requests'**
  String get networkRuleMatchGroup;

  /// No description provided for @networkRuleActionGroup.
  ///
  /// In en, this message translates to:
  /// **'What happens'**
  String get networkRuleActionGroup;

  /// No description provided for @networkRuleMatchesAll.
  ///
  /// In en, this message translates to:
  /// **'With no conditions, the rule applies to every request.'**
  String get networkRuleMatchesAll;

  /// No description provided for @navigationEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Open another screen of your app and the transition appears here.'**
  String get navigationEmptyHint;

  /// No description provided for @storageNoKeysHint.
  ///
  /// In en, this message translates to:
  /// **'Values your app saves in this storage appear here.'**
  String get storageNoKeysHint;

  /// No description provided for @composerSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get composerSending;

  /// No description provided for @composerClearUrl.
  ///
  /// In en, this message translates to:
  /// **'Clear URL'**
  String get composerClearUrl;

  /// No description provided for @metadataApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get metadataApp;

  /// No description provided for @metadataEnvironment.
  ///
  /// In en, this message translates to:
  /// **'Environment'**
  String get metadataEnvironment;

  /// No description provided for @metadataDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get metadataDevice;

  /// No description provided for @metadataSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get metadataSystem;

  /// No description provided for @metadataLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get metadataLanguage;

  /// No description provided for @bugReportSetup.
  ///
  /// In en, this message translates to:
  /// **'Add more details to reports'**
  String get bugReportSetup;

  /// No description provided for @replayEnlarge.
  ///
  /// In en, this message translates to:
  /// **'Enlarge picture'**
  String get replayEnlarge;

  /// No description provided for @inspectorSelectFirst.
  ///
  /// In en, this message translates to:
  /// **'Select a widget first, then press Compare.'**
  String get inspectorSelectFirst;

  /// No description provided for @inspectorCopyRenderTree.
  ///
  /// In en, this message translates to:
  /// **'Copy render tree'**
  String get inspectorCopyRenderTree;

  /// No description provided for @inspectorRenderTreeCopied.
  ///
  /// In en, this message translates to:
  /// **'Render tree copied'**
  String get inspectorRenderTreeCopied;

  /// No description provided for @inspectorRenderTreePartlyCopied.
  ///
  /// In en, this message translates to:
  /// **'Only the start of the render tree was copied'**
  String get inspectorRenderTreePartlyCopied;

  /// No description provided for @inspectorDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get inspectorDetails;

  /// No description provided for @inspectorZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get inspectorZoomIn;

  /// No description provided for @inspectorZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get inspectorZoomOut;

  /// No description provided for @inspectorSelectColor.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get inspectorSelectColor;

  /// No description provided for @inspectorChooseColorHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a color on the screen'**
  String get inspectorChooseColorHint;

  /// No description provided for @inspectorThemeColor.
  ///
  /// In en, this message translates to:
  /// **'Theme color'**
  String get inspectorThemeColor;

  /// No description provided for @inspectorWhiteText.
  ///
  /// In en, this message translates to:
  /// **'White text'**
  String get inspectorWhiteText;

  /// No description provided for @inspectorBlackText.
  ///
  /// In en, this message translates to:
  /// **'Black text'**
  String get inspectorBlackText;

  /// No description provided for @inspectorCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get inspectorCopied;

  /// No description provided for @performanceOverlay.
  ///
  /// In en, this message translates to:
  /// **'Performance overlay'**
  String get performanceOverlay;

  /// No description provided for @performanceOverlayPause.
  ///
  /// In en, this message translates to:
  /// **'Pause performance overlay'**
  String get performanceOverlayPause;

  /// No description provided for @performanceOverlayResume.
  ///
  /// In en, this message translates to:
  /// **'Resume performance overlay'**
  String get performanceOverlayResume;

  /// No description provided for @performanceOverlayReset.
  ///
  /// In en, this message translates to:
  /// **'Reset session stats'**
  String get performanceOverlayReset;

  /// No description provided for @performanceOverlayPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get performanceOverlayPaused;

  /// No description provided for @bugReportCopyText.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get bugReportCopyText;

  /// No description provided for @bugReportTextCopied.
  ///
  /// In en, this message translates to:
  /// **'Report text copied'**
  String get bugReportTextCopied;

  /// No description provided for @bugReportEarlierSteps.
  ///
  /// In en, this message translates to:
  /// **'Earlier steps in the file: {count}'**
  String bugReportEarlierSteps(int count);

  /// No description provided for @bugReportSendTo.
  ///
  /// In en, this message translates to:
  /// **'Send to {destination}'**
  String bugReportSendTo(String destination);

  /// No description provided for @bugReportSendToTracker.
  ///
  /// In en, this message translates to:
  /// **'Send to tracker'**
  String get bugReportSendToTracker;

  /// No description provided for @bugReportDraftCleared.
  ///
  /// In en, this message translates to:
  /// **'Report draft cleared'**
  String get bugReportDraftCleared;

  /// No description provided for @bugReportNotSent.
  ///
  /// In en, this message translates to:
  /// **'The report was not sent. Your text is kept. Try again or choose another way.'**
  String get bugReportNotSent;

  /// No description provided for @bugReportChooseFromReplay.
  ///
  /// In en, this message translates to:
  /// **'Choose from replay'**
  String get bugReportChooseFromReplay;

  /// No description provided for @bugReportUseFrame.
  ///
  /// In en, this message translates to:
  /// **'Use this picture'**
  String get bugReportUseFrame;

  /// No description provided for @bugReportRemoveError.
  ///
  /// In en, this message translates to:
  /// **'Remove error'**
  String get bugReportRemoveError;

  /// No description provided for @bugReportErrorCode.
  ///
  /// In en, this message translates to:
  /// **'Error code: {code}'**
  String bugReportErrorCode(String code);

  /// No description provided for @bugReportFailedRequests.
  ///
  /// In en, this message translates to:
  /// **'Failed requests'**
  String get bugReportFailedRequests;

  /// No description provided for @bugReportFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get bugReportFieldRequired;

  /// No description provided for @bugReportDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get bugReportDetails;

  /// No description provided for @bugReportLastLaunch.
  ///
  /// In en, this message translates to:
  /// **'Report the last launch'**
  String get bugReportLastLaunch;

  /// No description provided for @bugReportAboutLastLaunch.
  ///
  /// In en, this message translates to:
  /// **'This report is about the last launch'**
  String get bugReportAboutLastLaunch;

  /// No description provided for @bugReportCurrentLaunch.
  ///
  /// In en, this message translates to:
  /// **'Report this launch instead'**
  String get bugReportCurrentLaunch;

  /// No description provided for @markMoment.
  ///
  /// In en, this message translates to:
  /// **'Mark moment'**
  String get markMoment;

  /// No description provided for @momentMarked.
  ///
  /// In en, this message translates to:
  /// **'Moment marked. Describe it later in the bug report.'**
  String get momentMarked;

  /// No description provided for @bugReportMarks.
  ///
  /// In en, this message translates to:
  /// **'Marked moments'**
  String get bugReportMarks;

  /// No description provided for @bugReportRemoveMark.
  ///
  /// In en, this message translates to:
  /// **'Remove mark'**
  String get bugReportRemoveMark;

  /// No description provided for @markLogDesc.
  ///
  /// In en, this message translates to:
  /// **'A moment the tester marked for a bug report'**
  String get markLogDesc;

  /// No description provided for @sessionResponses.
  ///
  /// In en, this message translates to:
  /// **'Repeat server responses'**
  String get sessionResponses;

  /// No description provided for @sessionResponsesHint.
  ///
  /// In en, this message translates to:
  /// **'The app gets these responses from the file instead of asking the server.'**
  String get sessionResponsesHint;

  /// No description provided for @sessionResponsesMasked.
  ///
  /// In en, this message translates to:
  /// **'Has hidden values. Added turned off.'**
  String get sessionResponsesMasked;

  /// No description provided for @sessionResponsesMaskedHint.
  ///
  /// In en, this message translates to:
  /// **'Fill in the hidden values in the network rules, then turn those responses on.'**
  String get sessionResponsesMaskedHint;

  /// No description provided for @sessionResponsesAdd.
  ///
  /// In en, this message translates to:
  /// **'Add responses: {count}'**
  String sessionResponsesAdd(int count);

  /// No description provided for @bugReportSendLater.
  ///
  /// In en, this message translates to:
  /// **'Send later'**
  String get bugReportSendLater;

  /// No description provided for @bugReportKept.
  ///
  /// In en, this message translates to:
  /// **'Report kept on this device. Days until it is deleted: {days}.'**
  String bugReportKept(int days);

  /// No description provided for @bugReportNotKept.
  ///
  /// In en, this message translates to:
  /// **'Could not keep the report on this device.'**
  String get bugReportNotKept;

  /// No description provided for @bugReportUnsent.
  ///
  /// In en, this message translates to:
  /// **'Unsent reports: {count}'**
  String bugReportUnsent(int count);

  /// No description provided for @bugReportDeleteUnsent.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get bugReportDeleteUnsent;

  /// No description provided for @bugReportStillUnsent.
  ///
  /// In en, this message translates to:
  /// **'The report is still not sent. Try again when the connection is back.'**
  String get bugReportStillUnsent;

  /// No description provided for @bugReportNotDeleted.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the report.'**
  String get bugReportNotDeleted;

  /// No description provided for @sessionResponsesReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced the responses added earlier'**
  String get sessionResponsesReplaced;
}

class _ISpectGeneratedLocalizationDelegate
    extends LocalizationsDelegate<ISpectGeneratedLocalization> {
  const _ISpectGeneratedLocalizationDelegate();

  @override
  Future<ISpectGeneratedLocalization> load(Locale locale) {
    return SynchronousFuture<ISpectGeneratedLocalization>(
      lookupISpectGeneratedLocalization(locale),
    );
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'ckb',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'ja',
    'kk',
    'ko',
    'ku',
    'pt',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_ISpectGeneratedLocalizationDelegate old) => false;
}

ISpectGeneratedLocalization lookupISpectGeneratedLocalization(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return ISpectGeneratedLocalizationAr();
    case 'ckb':
      return ISpectGeneratedLocalizationCkb();
    case 'de':
      return ISpectGeneratedLocalizationDe();
    case 'en':
      return ISpectGeneratedLocalizationEn();
    case 'es':
      return ISpectGeneratedLocalizationEs();
    case 'fr':
      return ISpectGeneratedLocalizationFr();
    case 'hi':
      return ISpectGeneratedLocalizationHi();
    case 'ja':
      return ISpectGeneratedLocalizationJa();
    case 'kk':
      return ISpectGeneratedLocalizationKk();
    case 'ko':
      return ISpectGeneratedLocalizationKo();
    case 'ku':
      return ISpectGeneratedLocalizationKu();
    case 'pt':
      return ISpectGeneratedLocalizationPt();
    case 'ru':
      return ISpectGeneratedLocalizationRu();
    case 'zh':
      return ISpectGeneratedLocalizationZh();
  }

  throw FlutterError(
    'ISpectGeneratedLocalization.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
