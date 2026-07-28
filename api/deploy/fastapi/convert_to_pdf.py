import os
import re
import subprocess
import markdown

def convert_md_to_pdf():
    base_dir = os.path.dirname(os.path.abspath(__file__))
    md_path = os.path.join(base_dir, "RANDOM_FOREST_EXPLANATION.md")
    html_path = os.path.join(base_dir, "RANDOM_FOREST_EXPLANATION.html")
    pdf_path = os.path.join(base_dir, "RANDOM_FOREST_EXPLANATION.pdf")

    with open(md_path, "r", encoding="utf-8") as f:
        md_content = f.read()

    # Convert markdown to html with tables and code blocks extensions
    html_body = markdown.markdown(
        md_content,
        extensions=["tables", "fenced_code", "toc", "attr_list", "def_list"]
    )

    # Full HTML template with Google Fonts, Mermaid.js support, and print-optimized CSS
    html_template = f"""<!DOCTYPE html>
<html lang="vi">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Hướng Dẫn Thuật Toán Random Forest & Hệ Thống Gợi Ý Audio</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&family=Fira+Code:wght@400;500&display=swap" rel="stylesheet">
    <script src="https://cdn.jsdelivr.net/npm/mermaid/dist/mermaid.min.min.js"></script>
    <script>mermaid.initialize({{startOnLoad:true, theme:'neutral'}});</script>
    <style>
        @page {{
            size: A4;
            margin: 20mm 15mm 20mm 15mm;
        }}
        body {{
            font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            line-height: 1.6;
            color: #1e293b;
            background-color: #ffffff;
            max-width: 900px;
            margin: 0 auto;
            padding: 40px 20px;
        }}
        h1 {{
            font-size: 26px;
            font-weight: 700;
            color: #0f172a;
            border-bottom: 3px solid #3b82f6;
            padding-bottom: 10px;
            margin-top: 0;
        }}
        h2 {{
            font-size: 20px;
            font-weight: 600;
            color: #1e3a8a;
            margin-top: 30px;
            border-bottom: 1px solid #e2e8f0;
            padding-bottom: 6px;
        }}
        h3 {{
            font-size: 16px;
            font-weight: 600;
            color: #2563eb;
            margin-top: 20px;
        }}
        p, li {{
            font-size: 14px;
            color: #334155;
        }}
        code {{
            font-family: 'Fira Code', monospace;
            background-color: #f1f5f9;
            color: #0f172a;
            padding: 2px 6px;
            border-radius: 4px;
            font-size: 13px;
        }}
        pre {{
            background-color: #0f172a;
            color: #f8fafc;
            padding: 16px;
            border-radius: 8px;
            overflow-x: auto;
            font-family: 'Fira Code', monospace;
            font-size: 12.5px;
            line-height: 1.5;
        }}
        pre code {{
            background-color: transparent;
            color: inherit;
            padding: 0;
        }}
        blockquote {{
            border-left: 4px solid #3b82f6;
            background-color: #eff6ff;
            margin: 16px 0;
            padding: 12px 18px;
            border-radius: 0 8px 8px 0;
        }}
        blockquote p {{
            margin: 0;
            color: #1e40af;
            font-weight: 500;
        }}
        table {{
            width: 100%;
            border-collapse: collapse;
            margin: 20px 0;
            font-size: 13.5px;
        }}
        th, td {{
            border: 1px solid #cbd5e1;
            padding: 10px 12px;
            text-align: left;
        }}
        th {{
            background-color: #f1f5f9;
            color: #0f172a;
            font-weight: 600;
        }}
        tr:nth-child(even) {{
            background-color: #f8fafc;
        }}
        img {{
            max-width: 100%;
            height: auto;
            border-radius: 6px;
            margin: 15px 0;
            box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1);
        }}
        .mermaid {{
            background-color: #f8fafc;
            padding: 16px;
            border-radius: 8px;
            border: 1px solid #e2e8f0;
            text-align: center;
            margin: 20px 0;
        }}
        @media print {{
            body {{
                padding: 0;
                max-width: 100%;
            }}
            pre, blockquote, table, img {{
                page-break-inside: avoid;
            }}
            h1, h2, h3 {{
                page-break-after: avoid;
            }}
        }}
    </style>
</head>
<body>
    {html_body}
</body>
</html>
"""

    with open(html_path, "w", encoding="utf-8") as f:
        f.write(html_template)

    print(f"Generated HTML file: {html_path}")

    # Try printing HTML to PDF using MS Edge headless
    edge_paths = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        "msedge"
    ]

    edge_exe = None
    for path in edge_paths:
        if os.path.exists(path) or path == "msedge":
            edge_exe = path
            break

    if edge_exe:
        cmd = [
            edge_exe,
            "--headless",
            "--disable-gpu",
            f"--print-to-pdf={pdf_path}",
            html_path
        ]
        try:
            print("Converting HTML to PDF via MS Edge headless...")
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
            if os.path.exists(pdf_path):
                print(f"SUCCESS: PDF file generated at {pdf_path}")
                return pdf_path
        except Exception as e:
            print(f"MS Edge PDF conversion failed: {e}")

    print("HTML file is ready for browser printing (Ctrl+P -> Save as PDF).")
    return html_path

if __name__ == "__main__":
    convert_md_to_pdf()
