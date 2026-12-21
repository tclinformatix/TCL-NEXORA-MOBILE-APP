/// What an ERP record's route is given: its id, and the company it was opened
/// under when the page that led there knows it. A record does not always say
/// whose it is, and its forms need to.
typedef ErpRecordArgs = ({String id, String? companyId});

/// Reads the route's arguments: the record above, or a bare id from a deep
/// link.
ErpRecordArgs erpRecordArgs(Object? arguments) => switch (arguments) {
  (id: final String id, companyId: final String? companyId) => (
    id: id,
    companyId: companyId,
  ),
  _ => (id: '$arguments', companyId: null),
};
