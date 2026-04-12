#!/usr/bin/env python3
"""
Extract ending account value and date from Schwab brokerage statement PDFs.
"""

import re
import subprocess
import sys
from pathlib import Path


def extract_pdf_text(pdf_path: str) -> str:
    """Extract text from PDF using pdftotext (poppler) or fallback to PyMuPDF."""
    try:
        result = subprocess.run(
            ["pdftotext", "-layout", pdf_path, "-"],
            capture_output=True,
            text=True,
            check=True
        )
        return result.stdout
    except (subprocess.CalledProcessError, FileNotFoundError):
        try:
            import fitz  # PyMuPDF
            doc = fitz.open(pdf_path)
            text = ""
            for page in doc:
                text += page.get_text()
            doc.close()
            return text
        except ImportError:
            raise RuntimeError(
                "Could not extract PDF text. Install poppler (brew install poppler) "
                "or PyMuPDF (pip install pymupdf)"
            )


def extract_statement_data(pdf_path: str) -> dict:
    """
    Extract the ending account value date and amount from a Schwab statement PDF.
    
    Returns:
        dict with 'date' (MM/DD format) and 'value' (float)
    """
    text = extract_pdf_text(pdf_path)
    
    # Pattern: "Ending Account Value as of MM/DD"
    date_pattern = r"Ending Account Value as of (\d{2}/\d{2})"
    date_match = re.search(date_pattern, text)
    
    if not date_match:
        raise ValueError(f"Could not find 'Ending Account Value as of' date in {pdf_path}")
    
    date = date_match.group(1)
    
    # The value appears after the date pattern, formatted as $XXX,XXX.XX
    # Look for dollar amount following the date match
    value_pattern = r"\$([0-9,]+\.\d{2})"
    
    # Search for value after the date match position
    remaining_text = text[date_match.end():]
    value_match = re.search(value_pattern, remaining_text)
    
    if not value_match:
        raise ValueError(f"Could not find ending account value amount in {pdf_path}")
    
    value_str = value_match.group(1).replace(",", "")
    value = float(value_str)
    
    return {
        "date": date,
        "value": value
    }


def main():
    if len(sys.argv) < 2:
        print("Usage: python extract_schwab_statement.py <pdf_file> [pdf_file2 ...]")
        sys.exit(1)
    
    for pdf_path in sys.argv[1:]:
        path = Path(pdf_path)
        if not path.exists():
            print(f"Error: File not found: {pdf_path}")
            continue
        
        try:
            data = extract_statement_data(pdf_path)
            print(f"{path.name}:")
            print(f"  Date: {data['date']}")
            print(f"  Ending Account Value: ${data['value']:,.2f}")
            print()
        except Exception as e:
            print(f"Error processing {pdf_path}: {e}")


if __name__ == "__main__":
    main()
