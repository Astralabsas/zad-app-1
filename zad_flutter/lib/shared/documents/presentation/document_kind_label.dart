/// What the screen calls a document, in the app's language.
library;

import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/documents/domain/important_document.dart';

/// «جواز السفر», "Passport".
String documentKindLabel(ZadL10n l, DocumentKind kind) => l.docKind(kind.wire);

/// The name given to an other document, or its kind.
String documentTitle(ZadL10n l, ImportantDocument doc) =>
    doc.kind == DocumentKind.other && doc.label.isNotEmpty
    ? doc.label
    : documentKindLabel(l, doc.kind);
