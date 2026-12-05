# Running the Newsletter Script in Ubuntu

The script now finds the project inputs relative to itself. It creates the `outbox/` and `logs/` folders in the same project folder as `send-newsletters.sh`. No `sudo` is needed for this local run.

## 1. Open the project folder

In the Ubuntu terminal, run:

```bash
cd ~/Newsletter_M122/bereitstellung
```

Check that you are in the right place and that the files are there:

```bash
pwd
ls
```

You should see `send-newsletters.sh`, `customers`, and `newsletters`. If `cd` reports that the folder does not exist, check the exact folder name with `ls ~/Newsletter_M122`.

## 2. Run the script

```bash
bash ./send-newsletters.sh
```

The script reads `customers/kontakte.csv` and the templates in `newsletters/`. It does not send email. It writes one HTML newsletter per customer as a `.txt` file in `outbox/` and records the run in `logs/`.

## 3. Check Auftrag 2 results

Count the generated newsletter files:

```bash
find outbox -maxdepth 1 -type f -name '*.txt' | wc -l
```

With the supplied customer list, a successful run should create `52` files.

Open one generated newsletter:

```bash
less outbox/lena-schneider.txt
```

Press `q` to exit `less`. Although the filename ends in `.txt`, the contents are HTML.

View the sending log and Customer Care report:

```bash
tail -n 10 logs/sending-newsletters-log.txt
cat logs/customer-care-report.txt
```

If there were no errors, the Customer Care report can be empty.

## 4. Run it a second time

The script does not overwrite existing newsletters. To make a fresh set while keeping logs in the project's `logs/` folder, run:

```bash
OUTBOX_DIR="$PWD/outbox-test-2" bash ./send-newsletters.sh
```

## If something goes wrong

- `No such file or directory`: check `pwd`, then make sure you ran `cd ~/Newsletter_M122/bereitstellung` and that the project files are listed by `ls`.
- `Permission denied`: run it with `bash ./send-newsletters.sh`; this does not require the executable permission bit.
- `Ausgabedatei existiert bereits`: the output folder already has that customer's file. Use a new folder as shown in step 4.

The supplied project does not include image files. Newsletter files will still be created, but images will not display until the referenced images are added.
