/**
 * Helper xuất dữ liệu ra file CSV
 */

export function objectsToCSV<T extends Record<string, unknown>>(
  data: T[],
  columns?: { key: string; header: string }[]
): string {
  if (data.length === 0) return "";
  const cols = columns || Object.keys(data[0]).map((key) => ({ key, header: key }));
  const headerRow = cols.map((col) => escapeCSVField(col.header)).join(",");
  const dataRows = data.map((row) =>
    cols.map((col) => {
      const value = row[col.key];
      if (value === null || value === undefined) return "";
      if (typeof value === "object") return escapeCSVField(JSON.stringify(value));
      return escapeCSVField(String(value));
    }).join(",")
  );
  return [headerRow, ...dataRows].join("\n");
}

function escapeCSVField(field: string): string {
  if (field.includes(",") || field.includes('"') || field.includes("\n")) {
    return `"${field.replace(/"/g, '""')}"`;
  }
  return field;
}

export function downloadCSV(csvContent: string, filename: string): void {
  const bomBytes = new Uint8Array([0xef, 0xbb, 0xbf]);
  const encodedContent = new TextEncoder().encode(csvContent);
  const blob = new Blob([bomBytes, encodedContent], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
}
