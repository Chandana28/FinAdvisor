# TrueNorthSpend UI prototype

Open `index.html` in a modern browser. No installation, server, or network access is required.

This is a fictional, in-memory design prototype, not the Android app. Do not enter real personal or financial data. Data resets on refresh. Registration, profile updates, and deletion only simulate their UI flows; device authentication, encryption, secure deletion, bank-statement import, and real financial calculations are not implemented.

For review, register with the prefilled fictional details, navigate the four screens, add a fictional expense, filter transactions, and try editing or deleting the demo profile. Profile fields accept only reserved example addresses and fictional phone placeholders. Deletion clears in-memory transactions, but illustrative dashboard totals and charts are fixed examples; refreshing reloads the original sample data. The monthly summary also reflects newly added or imported demo expenses. Chart, category breakdown, and budgets do not reflect those entries.

The import screen can review its built-in examples or read `sample-expenses.csv` from this folder locally. Only use fictional data. The supported proof-of-concept CSV format has exactly the header `date,description,amount`, valid `YYYY-MM-DD` dates, and positive INR amounts with up to two decimal places. Descriptions can be quoted; standard doubled quotes are supported. Files are limited to 100 KB and 1,000 transactions. Invalid files display row errors and cannot be added until corrected. This is not a bank or UPI statement format. Duplicate warnings use exact date, description, and amount matches and require user review; they are not definitive.

Run parser tests with `node --test csv.test.js` from this folder.
