String sqlIdentifier(String value) => '"${value.replaceAll('"', '""')}"';

String sqlLiteral(String value) => "'${value.replaceAll("'", "''")}'";

Iterable<String> splitStatements(String script) => script
    .split(';')
    .map((statement) => statement.trim())
    .where((statement) => statement.isNotEmpty);
