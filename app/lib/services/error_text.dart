import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import 'api_client.dart';

String errorText(BuildContext context, Object error) {
  final l = AppLocalizations.of(context);
  if (error is ApiFailure) {
    switch (error.code) {
      case 'NETWORK_ERROR':
      case 'NETWORK':
        return l.networkError;
      case 'AUTH_REQUIRED':
      case 'AUTH_INVALID':
      case 'AUTH_FLOW_CONSUMED':
      case 'AUTH_FLOW_NOT_FOUND':
      case 'AUTH_FLOW_EXPIRED':
      case 'AUTH_TIMEOUT':
        return l.sessionExpired;
      case 'BROWSER_OPEN_FAILED':
      case 'OAUTH_NOT_CONFIGURED':
        return l.loginBrowserOpenFailed;
      case 'OWNER_ONLY':
        return l.ownerOnly;
      case 'VALIDATION_FAILED':
      case 'INVALID_PLATFORM':
      case 'INVALID_EXPIRY_DATE':
      case 'INVALID_AMOUNT':
      case 'INVALID_TRANSLATION_PAIR':
      case 'INVALID_TRANSLATION_PROVIDER':
        return l.validationFailed;
      case 'SERVER_START_FAILED':
      case 'SERVER_START_TIMEOUT':
        return l.serverStartFailed;
      case 'SERVER_STOP_FAILED':
      case 'SERVER_STOP_TIMEOUT':
        return l.serverStopFailed;
      case 'NAPCAT_START_FAILED':
        return l.napcatStartFailed;
      case 'QQ_LOGIN_ATTEMPT_FAILED':
        return l.qqLoginFailed;
      case 'OCTOBER_TOGGLE_FAILED':
        return l.octoberToggleFailed;
      case 'OCTOBER_LIST_INVALID':
        return l.octoberListInvalid;
      case 'UPDATE_REPO_NOT_CONFIGURED':
        return l.updateNotConfigured;
      case 'UPDATE_CHECK_FAILED':
        return l.updateFailed;
    }
  }
  return l.operationFailed;
}

String errorTextFromCode(BuildContext context, String? code) {
  if (code == null) return '';
  final l = AppLocalizations.of(context);
  switch (code) {
    case 'NETWORK_ERROR':
    case 'NETWORK':
      return l.networkError;
    case 'AUTH_INVALID':
    case 'AUTH_TIMEOUT':
    case 'AUTH_FLOW_EXPIRED':
    case 'AUTH_REQUIRED':
      return l.sessionExpired;
    case 'BROWSER_OPEN_FAILED':
      return l.loginBrowserOpenFailed;
    case 'OWNER_ONLY':
      return l.ownerOnly;
    case 'SERVER_START_FAILED':
    case 'SERVER_START_TIMEOUT':
      return l.serverStartFailed;
    case 'SERVER_STOP_FAILED':
    case 'SERVER_STOP_TIMEOUT':
      return l.serverStopFailed;
    case 'UPDATE_REPO_NOT_CONFIGURED':
      return l.updateNotConfigured;
    case 'UPDATE_CHECK_FAILED':
      return l.updateFailed;
    default:
      return l.operationFailed;
  }
}
