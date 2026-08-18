# 🏦 Bank Loan Analysis

A data analysis project exploring bank loan portfolio performance, default
risk, and the key factors driving loan outcomes across grade, region,
purpose, income, and employment tenure.

## 📁 Project Structure
```
bank-loan-analysis/
├── Bank_Loan_Analysis.ipynb   # Main analysis notebook (fully executed)
├── bank_loan_data.csv         # Dataset (one row per loan)
├── requirements.txt           # Python dependencies
├── README.md                  # This file
└── .gitignore
```

## 📌 Dataset

A loan-level dataset with the following columns:

| Column | Description |
|---|---|
| `loan_id` | Unique loan identifier |
| `customer_id` | Customer reference (a customer may hold multiple loans) |
| `application_date` | Date the loan application was submitted |
| `funded_amount` | Amount disbursed to the borrower |
| `amount_received` | Total payments received to date |
| `loan_status` | Fully Paid / Charged Off / Current |
| `term` | Loan term in months (36 or 60) |
| `interest_rate` | Annual interest rate |
| `purpose` | Stated purpose of the loan |
| `region` | Geographic region of the borrower |
| `annual_income` | Borrower's stated annual income |
| `employment_length` | Borrower's employment tenure |
| `grade` | Credit grade, A (lowest risk) to G (highest risk) |

## 🔍 What's Inside the Notebook

1. Import libraries
2. Load dataset (shape, info, preview)
3. Data cleaning (missing values, duplicates, invalid values, date parsing,
   dtype fixes)
4. Exploratory Data Analysis -- good vs. bad loan classification, portfolio
   KPIs, region/purpose distribution and default rate, grade/term
   performance, income and employment-length analysis, time-based trends
5. Visualizations -- line chart, pie chart, bar chart, boxplot, heatmap
6. Key factors driving default risk
7. Key insights & findings (7 data-backed takeaways)
8. Summary & actionable recommendations for lending strategy and risk
   management

## 🚀 How to Run

```bash
git clone <https://github.com/arifreha427-svg/bank-loan-analysis>
cd bank-loan-analysis
pip install -r requirements.txt
jupyter notebook Bank_Loan_Analysis.ipynb
```

## 🛠️ Tech Stack

- Python 3
- pandas, numpy
- matplotlib, seaborn
- Jupyter Notebook

## 👤 Author

Reha Arif -- Full Stack Developer & Data Analyst
