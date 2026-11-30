# Running the Newsletter Script

Follow these steps on Windows using WSL. The script runs in Linux, not directly in PowerShell, and you do not need `sudo` for this test setup.

## 1. Open Ubuntu in WSL

In PowerShell, run:

```powershell
wsl -d Ubuntu
```

Press Enter. Continue with the remaining commands in the Ubuntu terminal.

## 2. Check that the project files are accessible

The project is stored on the Windows drive. In Ubuntu, set the project path and list its files:

```bash
BASE=/mnt/c/Users/TAAGUIL3/develop/Bash_Newsletter/bereitstellung
ls "$BASE"
```

You should see folders such as `customers` and `newsletters`, and the `send-newsletters.sh` script. If not, check that the Windows folder path is correct.

## 3. Create a fresh output and log folder

This makes a uniquely named folder for this run, so existing newsletter files will not cause overwrite errors:

```bash
RUN="$HOME/qualipet-run-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$RUN/outbox" "$RUN/logs"
```

## 4. Set the input and output paths

Run these commands in the same Ubuntu terminal:

```bash
export CUSTOMERS_CSV="$BASE/customers/kontakte.csv"
export NEWSLETTER_DIR="$BASE/newsletters"
export OUTBOX_DIR="$RUN/outbox"
export LOG_DIR="$RUN/logs"
```

The script reads the customer list and newsletter templates from the project. It writes generated newsletters and logs to the fresh folder under your WSL home directory.

## 5. Run the script

```bash
bash "$BASE/send-newsletters.sh"
```

The script creates simulated newsletters only; it does not send real email. Each output file has a `.txt` extension but contains HTML.

## 6. Check the results

Count the generated newsletter files:

```bash
find "$OUTBOX_DIR" -maxdepth 1 -type f -name '*.txt' | wc -l
```

With the supplied customer list, a clean first run should produce `52`.

View the end of the run log:

```bash
tail -n 10 "$LOG_DIR/sending-newsletters-log.txt"
```

View any Customer Care error report:

```bash
cat "$LOG_DIR/customer-care-report.txt"
```

If there were no errors, the report may be empty.

## Run it again

Repeat steps 3–6. Step 3 creates a new output folder each time. This matters because the script intentionally does not overwrite existing customer files.

## Images

The supplied project does not include image files. Newsletters will still be generated, but images will not display until the referenced images are provided. Image paths are relative to the output folder: with the default server paths, place them under `/srv/marketing/newsletters/images/`. For the WSL test above, the corresponding location would be `$RUN/newsletters/images/`.
