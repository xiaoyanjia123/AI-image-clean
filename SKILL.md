---
name: clean-image-ai-credentials
description: "清洗 PNG 图片中的 AI 来源标识和元数据。用于移除 C2PA、Content Credentials、XMP、EXIF、gpt-image-2 来源凭据等信息；支持单个 PNG 或文件夹，并在文件夹模式下跳过 cleaned 目录中已有同名结果，只处理尚未清洗的图片。"
---

# 清洗图片AI标识

## Overview

Use this skill to clean `.png` images by pixel-reencoding them into new PNG files. The input can be either a folder or one specific PNG file. Preserve the original files and write cleaned files to a `cleaned/` folder by default.

This v1 skill only handles PNG files. For folder input, it processes only the current folder level. It does not recurse into subfolders and does not process JPG, WebP, HEIC, TIFF, or other formats.

## Workflow

1. Confirm the user provided a folder path or a specific `.png` file path.
2. Run `scripts/clean-png-ai-credentials.ps1` with `-InputPath` set to that path.
3. Use `-OutputPath` only when the user explicitly wants a non-default output folder.
4. For folder input, let the script inspect the output folder and skip source PNG files whose exact file names already exist there.
5. Report the output folder, PNG count, skipped count, pending count, cleaned count, and failed count. If failures exist, also report their file names and messages.

Example:

```powershell
powershell -ExecutionPolicy Bypass -File "<skill-directory>\scripts\clean-png-ai-credentials.ps1" -InputPath "D:\images"
```

Single PNG file:

```powershell
powershell -ExecutionPolicy Bypass -File "<skill-directory>\scripts\clean-png-ai-credentials.ps1" -InputPath "D:\images\sample.png"
```

With a custom output folder:

```powershell
powershell -ExecutionPolicy Bypass -File "<skill-directory>\scripts\clean-png-ai-credentials.ps1" -InputPath "D:\images" -OutputPath "D:\images\cleaned"
```

## Behavior

- If `-InputPath` is a folder, process only `.png` files directly inside that folder.
- If `-InputPath` is a file, require it to be a `.png` and process only that file.
- Preserve all original files.
- For folder input, create `<InputPath>\cleaned` when `-OutputPath` is omitted.
- For file input, create `<file parent>\cleaned` when `-OutputPath` is omitted.
- For folder input, keep the original file name and treat an existing same-name PNG in the output folder as already cleaned. Skip it instead of creating another copy.
- For single-file input, keep the original file name when possible. If the output name already exists, append `-cleaned-001`, `-cleaned-002`, and so on.
- Do not create a CSV or other persistent report.
- Continue processing remaining PNG files when one file fails.

## Cleaning Method

The script uses PowerShell with `.NET System.Drawing` to read image pixels, draw them into a fresh bitmap, and save a new PNG. It intentionally does not copy original PNG metadata chunks, EXIF, XMP, C2PA, Content Credentials, or other provenance data.

This is a practical metadata-stripping workflow, not a cryptographic guarantee. For strict verification, inspect outputs with a C2PA-aware tool or Content Credentials verifier after cleaning.
