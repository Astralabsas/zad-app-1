/// Whether a failure is the network itself (no connection, a timeout), as
/// opposed to the server answering with something the screen cannot use.
///
/// Error states say «اتأكد من النت» only when this is true; any other failure
/// reads as a plain empty state, never as a connection problem.
library;

import 'dart:async';
import 'dart:io' show HttpException, SocketException;

import 'package:http/http.dart' as http;

/// True for connection failures and timeouts.
bool isNetworkError(Object? error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HttpException ||
    error is http.ClientException;
