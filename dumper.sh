#!/bin/bash

# Clear Screen
tput reset 2>/dev/null || clear

# Unset Every Variables That We Are Gonna Use Later
unset PROJECT_DIR INPUTDIR UTILSDIR OUTDIR WORK_TMPDIR FILEPATH FILE EXTENSION UNZIP_DIR ArcPath

# Resize Terminal Window To Atleast 30x90 For Better View
printf "\033[8;30;90t" || true

# Banner
function __bannerTop() {
	local GREEN='\033[0;32m'
	local NC='\033[0m'
	echo -e \
	${GREEN}"
	██████╗░██╗░░░██╗███╗░░░███╗██████╗░██████╗░██╗░░██╗
	██╔══██╗██║░░░██║████╗░████║██╔══██╗██╔══██╗╚██╗██╔╝
	██║░░██║██║░░░██║██╔████╔██║██████╔╝██████╔╝░╚███╔╝░
	██║░░██║██║░░░██║██║╚██╔╝██║██╔═══╝░██╔══██╗░██╔██╗░
	██████╔╝╚██████╔╝██║░╚═╝░██║██║░░░░░██║░░██║██╔╝╚██╗
	╚═════╝░░╚═════╝░╚═╝░░░░░╚═╝╚═╝░░░░░╚═╝░░╚═╝╚═╝░░╚═╝
	"${NC}
}

# Usage/Help
function _usage() {
	printf "  \e[1;32;40m \u2730 Usage: \$ %s [OPTIONS] <Firmware File/Extracted Folder -OR- Supported Website Link> \e[0m\n" "${0}"
	printf "\t\e[1;32m -> Firmware File: The .zip/.rar/.7z/.tar/.bin/.ozip/.kdz etc. file \e[0m\n"
	printf "\t\e[1;32m -> OPTIONS: \e[0m\n"
	printf "\t   -p, --push-only             Push only (Skip extraction)\n"
	printf "\t   -r, --readme-only [folder]  Generate README.md only from an extracted folder\n"
	printf "\t   -m, --mode <local|gitlab|github>   Choose output mode (default: local)\n"
	printf "\t   -g, --gitlab                Shortcut for --mode gitlab\n"
	printf "\t   -b, --github                Shortcut for --mode github\n"
	printf "\t   -l, --local                 Shortcut for --mode local\n"
	printf "\t   --public                    Create repo as public (default: private)\n"
	printf "\t   -h, --help                  Show this help and exit\n\n"

	printf " \e[1;34m >> Supported Websites: \e[0m\n"
	printf "\e[36m\t1. Directly Accessible Download Link From Any Website\n"
	printf "\t2. Filehosters like - mega.nz | mediafire | gdrive | onedrive | androidfilehost\e[0m\n"
	printf "\t\e[33m >> Must Wrap Website Link Inside Single-quotes ('')\e[0m\n"

	printf " \e[1;34m >> Supported File Formats For Direct Operation:\e[0m\n"
	printf "\t\e[36m *.zip | *.rar | *.7z | *.tar | *.tar.gz | *.tgz | *.tar.md5\n"
	printf "\t *.ozip | *.ofp | *.ops | *.kdz | ruu_*exe\n"
	printf "\t system.new.dat | system.new.dat.br | system.new.dat.xz\n"
	printf "\t system.new.img | system.img | system-sign.img | UPDATE.APP\n"
	printf "\t *.emmc.img | *.img.ext4 | system.bin | system-p | payload.bin\n"
	printf "\t *.nb0 | .*chunk* | *.pac | *super*.img | *system*.sin\e[0m\n\n"
}

# Welcome Banner
printf "\e[32m" && __bannerTop && printf "\e[0m"

# Parse CLI options
MODE="gitlab"
REPO_VISIBILITY="private"
PUSH_ONLY=false
README_ONLY=false
while [[ $# -gt 0 ]]; do
	case "$1" in
		-p|--push-only)
			PUSH_ONLY=true; shift ;;
		-r|--readme-only)
			README_ONLY=true; shift ;;
		-m|--mode)
			MODE="$2"; shift 2 ;;
		-g|--gitlab)
			MODE="gitlab"; shift ;;
		-b|--github)
			MODE="github"; shift ;;
		-l|--local)
			MODE="local"; shift ;;
		--public)
			REPO_VISIBILITY="public"; shift ;;
		-h|--help)
			_usage; exit 0 ;;
		--)
			shift; break ;;
		-*)
			printf "\n  \e[1;31;40m Unknown option: %s \e[0m\n\n" "$1" ; _usage ; exit 1 ;;
		*)
			break ;;
	 esac
done

# Function Input Check (post-option parsing)
if [[ "${PUSH_ONLY}" == "false" && "${README_ONLY}" == "false" ]]; then
	if [[ $# -lt 1 ]]; then
		printf "\n  \e[1;31;40m \u2620 Error: No Input Is Given.\e[0m\n\n"
		_usage && exit 1
	elif [[ -z "${1}" ]]; then
		printf "\n  \e[1;31;40m ! BRUH: Enter Firmware Path.\e[0m\n\n"
		_usage && exit 1
	elif [[ ${#@} -gt 1 ]]; then
		printf "\n  \e[1;31;40m ! BRUH: Enter Only Firmware File Path.\e[0m\n\n"
		_usage && exit 1
	else
		_usage			# Output Usage By Default
	fi
fi

# Set Base Project Directory
PROJECT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null && pwd )"
if echo "${PROJECT_DIR}" | grep " "; then
	printf "\nProject Directory Path Contains Empty Space,\nPlace The Script In A Proper UNIX-Formatted Folder\n\n"
	exit 1
fi

# Source environment variables from .dumprxenv if it exists
if [[ -f "${PROJECT_DIR}/.dumprxenv" ]]; then
	source "${PROJECT_DIR}/.dumprxenv"
fi

# Cleanup trap — prevent disk space leaks on unexpected exit
cleanup() {
	if [[ -n "${WORK_TMPDIR:-}" && -d "${WORK_TMPDIR}" ]]; then
		rm -rf "${WORK_TMPDIR}"
	fi
}
trap cleanup EXIT

# Helper: Move downloaded file or copy local file to WORK_TMPDIR
stage_input_file() {
	mv -f "${INPUTDIR}"/"${FILE}" "${WORK_TMPDIR}"/"${FILE}" 2>/dev/null || cp -a "${FILEPATH}" "${WORK_TMPDIR}"/"${FILE}"
}

# Helper: Clear input dir, move content, and re-invoke the script
reload_and_rerun() {
	local reload_target="${1:-${PROJECT_DIR}/input/}"
	local fallback="${2:-}"
	cd "${PROJECT_DIR}"/ || exit
	if [[ -n "${fallback}" ]]; then
		( bash "${0}" --mode "${MODE}" "${reload_target}" 2>/dev/null || bash "${0}" --mode "${MODE}" "${fallback}" ) || exit 1
	else
		( bash "${0}" --mode "${MODE}" "${reload_target}" ) || exit 1
	fi
	exit
}

# Helper: Reset input directory
reset_inputdir() {
	mkdir -p "${INPUTDIR}" 2>/dev/null && rm -rf "${INPUTDIR:?}"/* 2>/dev/null
}

# Helper: Get first matching property value from build.prop files
# Usage: prop_get "key1:glob1 glob2" "key2:glob3" ...
# Each argument is "property.key:file_glob [file_glob ...]"
# Returns the first non-empty match and stops searching.
prop_get() {
	local entry key paths dir result
	for entry in "$@"; do
		key="${entry%%:*}"
		paths="${entry#*:}"
		for dir in $(eval echo ${paths} 2>/dev/null); do
			if [[ -d "${dir}" ]]; then
				# Use find to locate build*.prop in the directory or its subdirectories (like etc/)
				result=$(find "${dir}" -maxdepth 2 -type f -name "build*.prop" 2>/dev/null | xargs -r grep -m1 -oP "(?<=^${key}=).*" -hs 2>/dev/null | head -1)
				if [[ -n "${result}" ]]; then
					printf '%s' "${result}"
					return 0
				fi
			fi
		done
	done
	return 1
}

# Helper: Override variable only if a new value is found
# Usage: prop_override varname "key:files" ...
prop_override() {
	local varname="$1"; shift
	local new_val
	new_val=$(prop_get "$@")
	if [[ -n "${new_val}" ]]; then
		eval "${varname}=\"\${new_val}\""
	fi
}

# Sanitize And Generate Folders
INPUTDIR="${PROJECT_DIR}"/input		# Firmware Download/Preload Directory
UTILSDIR="${PROJECT_DIR}"/utils		# Contains Supportive Programs

# 7zz is also used outside the extraction-only path (e.g. -r on OPPO dumps).
if command -v 7zz >/dev/null 2>&1; then
	BIN_7ZZ=7zz
elif [[ -x "${UTILSDIR}/bin/7zz" ]]; then
	BIN_7ZZ="${UTILSDIR}/bin/7zz"
else
	BIN_7ZZ=""
fi

# Locate aapt2 for decoding overlay resources when apktool is unavailable.
AAPT2=""
if command -v aapt2 >/dev/null 2>&1; then
	AAPT2=$(command -v aapt2)
else
	for candidate in \
		"${ANDROID_HOME:-}/build-tools/"*/aapt2 \
		"${ANDROID_SDK_ROOT:-}/build-tools/"*/aapt2 \
		"${HOME:-}/Android/Sdk/build-tools/"*/aapt2 \
		/opt/android-sdk/build-tools/*/aapt2; do
		[[ -x "${candidate}" ]] && { AAPT2="${candidate}"; break; }
	done
fi

# Run privileged helpers directly as root, or through non-interactive sudo.
# This prevents password prompts/hangs when --local runs as a normal user.
run_privileged() {
	if [[ "${EUID}" -eq 0 ]]; then
		"$@"
	else
		sudo -n "$@"
	fi
}

# uvx is a convenience alias for "uv tool run". Provide it when only uv is
# installed so optional extraction/TWRP steps keep working in minimal setups.
if ! command -v uvx > /dev/null 2>&1 && [[ -x "${HOME:-}/.local/bin/uvx" ]]; then
	export PATH="${HOME}/.local/bin:${PATH}"
fi
if ! command -v uvx > /dev/null 2>&1; then
	if command -v uv > /dev/null 2>&1; then
		uvx() { uv tool run "$@"; }
	else
		uvx() { printf "uv/uvx not found, skipping optional Python tool.\n" >&2; return 127; }
	fi
fi

# Pick a writable output directory without assuming root, a writable $HOME, or
# a writable /tmp. Extraction may create the directory; push/readme-only modes
# only reuse an existing dump, so they never create an empty one by accident.
dir_has_props() {
	find "${1}" -maxdepth 4 -type f -name "build*.prop" -print -quit 2>/dev/null | grep -q .
}

# A directory passed to normal/--local mode may already be an extracted dump.
# Reuse it instead of rejecting it as "unsupported firmware".
is_extracted_dump() {
	find "${1}/system" -maxdepth 2 -type f -name "build*.prop" -print -quit 2>/dev/null | grep -q .
}

resolve_output_dir() {
	local create="${1:-false}" candidate
	for candidate in \
		"${DUMPRX_OUTDIR:-}" \
		"${HOME:+${HOME}/tmp/out}" \
		"/tmp/out" \
		"${PROJECT_DIR}/tmp/out" \
		"${PROJECT_DIR}/out"; do
		[[ -n "${candidate}" ]] || continue
		if [[ -d "${candidate}" && -w "${candidate}" ]]; then
			if [[ "${create}" == "true" ]] || dir_has_props "${candidate}"; then
				printf '%s\n' "${candidate}"
				return 0
			fi
		fi
		if [[ "${create}" == "true" ]] && mkdir -p "${candidate}" 2>/dev/null && [[ -w "${candidate}" ]]; then
			printf '%s\n' "${candidate}"
			return 0
		fi
	done
	return 1
}

ALREADY_EXTRACTED=false
if [[ "${PUSH_ONLY}" == "false" && "${README_ONLY}" == "false" && $# -gt 0 && -d "${1}" ]] && is_extracted_dump "${1}"; then
	ALREADY_EXTRACTED=true
	OUTDIR="$(cd "${1}" && pwd -P)" || exit 1
	PUSH_ONLY=true		# reuse the existing-dump path
	printf "Detected an extracted dump at %s; skipping extraction.\n" "${OUTDIR}"
fi

# --readme-only can point straight at an extracted dump. This avoids requiring
# $HOME/tmp/out (often unavailable to non-root users) and lets the mode run in
# a restricted workspace.
if [[ "${README_ONLY}" == "true" && $# -gt 0 ]]; then
	if [[ ! -d "${1}" ]]; then
		printf "\n  \e[1;31;40m \u2620 Error: Extracted Folder %s Not Found.\e[0m\n\n" "${1}"
		exit 1
	fi
	OUTDIR="$(cd "${1}" && pwd -P)" || exit 1
elif [[ "${ALREADY_EXTRACTED}" == "true" ]]; then
	: # OUTDIR points at the supplied extracted dump
else
	CREATE_OUTDIR=false
	[[ "${PUSH_ONLY}" == "false" && "${README_ONLY}" == "false" ]] && CREATE_OUTDIR=true
	if ! OUTDIR="$(resolve_output_dir "${CREATE_OUTDIR}")"; then
		printf "\n  \e[1;31;40m \u2620 Error: No Writable Output Directory Found.\e[0m\n"
		printf "  Create one or set DUMPRX_OUTDIR to a writable path.\n\n"
		exit 1
	fi
	OUTDIR="$(cd "${OUTDIR}" && pwd -P)" || exit 1
fi

if [[ "${README_ONLY}" == "true" || "${ALREADY_EXTRACTED}" == "true" ]] && [[ ! -w "${OUTDIR}" ]]; then
	printf "\n  \e[1;31;40m \u2620 Error: %s Is Not Writable.\e[0m\n\n" "${OUTDIR}"
	exit 1
fi

if [[ "${README_ONLY}" == "true" ]]; then
	# Keep scratch data out of the dump being re-read; use a writable temp dir.
	mkdir -p "${PROJECT_DIR}/tmp" 2>/dev/null
	WORK_TMPDIR="$(mktemp -d "${PROJECT_DIR}/tmp/dumprx-readme.XXXXXX" 2>/dev/null)" || \
		WORK_TMPDIR="$(mktemp -d "${TMPDIR:-/tmp}/dumprx-readme.XXXXXX" 2>/dev/null)" || \
		WORK_TMPDIR="$(mktemp -d "${OUTDIR}/.dumprx-readme.XXXXXX" 2>/dev/null)" || {
			printf "\n  \e[1;31;40m \u2620 Error: Cannot Create A Temporary Directory.\e[0m\n\n"
			exit 1
		}
else
	WORK_TMPDIR="${OUTDIR}/tmp"		# Temporary Working Directory
fi

if [[ "${PUSH_ONLY}" == "false" && "${README_ONLY}" == "false" ]]; then
	rm -rf "${WORK_TMPDIR}" 2>/dev/null
	if ! mkdir -p "${OUTDIR}" "${WORK_TMPDIR}" 2>/dev/null; then
		printf "\n  \e[1;31;40m \u2620 Error: Cannot Create %s.\e[0m\n\n" "${OUTDIR}"
		exit 1
	fi

	EXTERNAL_TOOLS=(
		bkerler/oppo_ozip_decrypt
		bkerler/oppo_decrypt
		marin-m/vmlinux-to-elf
		ShivamKumarJha/android_tools
		HemanthJabalpuri/pacextractor
	)

	for tool_slug in "${EXTERNAL_TOOLS[@]}"; do
		(
			if ! [[ -d "${UTILSDIR}"/"${tool_slug#*/}" ]]; then
				git clone -q https://github.com/"${tool_slug}".git "${UTILSDIR}"/"${tool_slug#*/}"
			else
				git -C "${UTILSDIR}"/"${tool_slug#*/}" pull -q
			fi
		) &
	done
	wait  # Wait for all parallel git operations to complete

	## See README.md File For Program Credits
	# Set Utility Program Alias
	SDAT2IMG="${UTILSDIR}"/sdat2img.py
	SIMG2IMG="${UTILSDIR}"/bin/simg2img
	PACKSPARSEIMG="${UTILSDIR}"/bin/packsparseimg
	UNSIN="${UTILSDIR}"/unsin
	PAYLOAD_EXTRACTOR="${UTILSDIR}"/bin/payload-dumper-go
	DTC="${UTILSDIR}"/dtc
	VMLINUX2ELF="${UTILSDIR}"/vmlinux-to-elf/vmlinux-to-elf
	KALLSYMS_FINDER="${UTILSDIR}"/vmlinux-to-elf/kallsyms-finder
	OZIPDECRYPT="${UTILSDIR}"/oppo_ozip_decrypt/ozipdecrypt.py
	OFP_QC_DECRYPT="${UTILSDIR}"/oppo_decrypt/ofp_qc_decrypt.py
	OFP_MTK_DECRYPT="${UTILSDIR}"/oppo_decrypt/ofp_mtk_decrypt.py
	OPSDECRYPT="${UTILSDIR}"/oppo_decrypt/opscrypto.py
	LPUNPACK="${UTILSDIR}"/lpunpack
	SPLITUAPP="${UTILSDIR}"/splituapp.py
	PACEXTRACTOR="${UTILSDIR}"/pacextractor/python/pacExtractor.py
	NB0_EXTRACT="${UTILSDIR}"/nb0-extract
	KDZ_EXTRACT="${UTILSDIR}"/kdztools/unkdz.py
	DZ_EXTRACT="${UTILSDIR}"/kdztools/undz.py
	RUUDECRYPT="${UTILSDIR}"/RUU_Decrypt_Tool
	EXTRACT_IKCONFIG="${UTILSDIR}"/extract-ikconfig
	UNPACKBOOT="${UTILSDIR}"/unpackboot.sh
	AML_EXTRACT="${UTILSDIR}"/aml-upgrade-package-extract
	AFPTOOL_EXTRACT="${UTILSDIR}"/bin/afptool
	RK_EXTRACT="${UTILSDIR}"/bin/rkImageMaker
	TRANSFER="${UTILSDIR}"/bin/transfer
	AVBTOOL="${UTILSDIR}"/avbtool.py

	# Set Names of Downloader Utility Programs
	MEGAMEDIADRIVE_DL="${UTILSDIR}"/downloaders/mega-media-drive_dl.sh
	AFHDL="${UTILSDIR}"/downloaders/afh_dl.py

	# EROFS
	FSCK_EROFS=${UTILSDIR}/bin/fsck.erofs

	# Partition List That Are Currently Supported
	PARTITIONS="
	system system_ext systemex system_other system_dlkm
	vendor vendor_dlkm vendor_boot vendor_kernel_boot
	product product_h
	odm odm_dlkm odmko
	boot init_boot recovery dtbo dtb modem tz vbmeta
	cust oem factory xrom hw_product mi_ext
	oppo_product opproduct preload preload_common special_preload
	my_preload my_odm my_stock my_operator my_country my_product my_company
	my_engineering my_heytap my_custom my_manifest my_carrier my_region
	my_bigball my_version
	tr_product tr_region tr_carrier tr_mi tr_preload tr_company tr_system
	tr_overlayfs tr_theme tr_manifest tr_misc
	preas preavs reserve version nt_log socko india
	"
	EXT4PARTITIONS="system vendor cust odm oem factory product xrom systemex oppo_product preload_common hw_product product_h preas preavs"
	OTHERPARTITIONS="tz.mbn:tz tz.img:tz modem.img:modem NON-HLOS:modem boot-verified.img:boot recovery-verified.img:recovery dtbo-verified.img:dtbo vbmeta-verified.img:vbmeta"

	# NOTE: $(pwd) is ${PROJECT_DIR}
	if [[ "${1}" == *"${PROJECT_DIR}/input"* ]] && [[ $(find "${INPUTDIR}" -maxdepth 1 -type f -size +10M -print | wc -l) -gt 1 ]]; then
		FILEPATH=$(printf "%s\n" "$1")		# Relative Path To Script
		FILEPATH=$(realpath "${FILEPATH}")	# Absolute Path
		printf "Copying Everything Into %s For Further Operations." "${WORK_TMPDIR}"
		cp -a "${FILEPATH}"/* "${WORK_TMPDIR}"/
		unset FILEPATH
	elif [[ "${1}" == *"${PROJECT_DIR}/input/"* ]] && [[ $(find "${INPUTDIR}" -maxdepth 1 -type f -size +300M -print | wc -l) -eq 1 ]]; then
		printf "Input Directory Exists And Contains File\n"
		cd "${INPUTDIR}"/ || exit
		# Input File Variables
		FILEPATH=$(find "$(pwd)" -maxdepth 1 -type f -size +300M 2>/dev/null)	# INPUTDIR's FILEPATH is Always File
		FILE=${FILEPATH##*/}
		EXTENSION=${FILEPATH##*.}
		if [[ "${EXTENSION}" =~ ^(zip|rar|7z|tar)$ ]]; then
			UNZIP_DIR=${FILE%.*}			# Strip The File Extention With %.*
		fi
	else
		# Attempt To Download File/Folder From Internet
		if [[ "${1}" =~ ^(https?|ftp)://.+$ ]]; then
			URL=${1}
			mkdir -p "${INPUTDIR}" 2>/dev/null
			cd "${INPUTDIR}"/ || exit
			rm -rf "${INPUTDIR:?}"/* 2>/dev/null
			if [[ "${URL}" == *"mega.nz"* || "${URL}" == *"mediafire.com"* || "${URL}" == *"drive.google.com"* ]]; then
				( "${MEGAMEDIADRIVE_DL}" "${URL}" ) || exit 1
			elif [[ "${URL}" == *"androidfilehost.com"* ]]; then
				( python3 "${AFHDL}" -l "${URL}" ) || exit 1
			elif [[ "${URL}" == *"/we.tl/"* ]]; then
				( "${TRANSFER}" "${URL}" ) || exit 1
		else
				if [[ "${URL}" == *"1drv.ms"* ]]; then URL=${URL/ms/ws}; fi
				aria2c -x16 -s8 --console-log-level=warn --summary-interval=0 --check-certificate=false "${URL}" || {
					wget -q --show-progress --progress=bar:force --no-check-certificate "${URL}" || exit 1
				}
			fi
			unset URL
			for f in *; do detox -r "${f}" 2>/dev/null; done		# Detox Filename
			# Input File Variables
			FILEPATH=$(find "$(pwd)" -maxdepth 1 -type f 2>/dev/null)	# Single File
			printf "\nWorking with %s\n\n" "${FILEPATH##*/}"
			[[ $(echo "${FILEPATH}" | tr ' ' '\n' | wc -l) -gt 1 ]] && FILEPATH=$(find "$(pwd)" -maxdepth 2 -type d) 	# Base Folder
		else
			# For Local File/Folder, Do Not Use Input Directory
			FILEPATH=$(printf "%s\n" "$1")		# Relative Path To Script
			FILEPATH=$(realpath "${FILEPATH}")	# Absolute Path
			if [[ "${1}" == *" "* ]]; then
				if [[ -w "${FILEPATH}" ]]; then
					detox -r "${FILEPATH}" 2>/dev/null
					FILEPATH=$(echo "${FILEPATH}" | inline-detox)
				fi
			fi
			[[ ! -e "${FILEPATH}" ]] && { echo -e "Input File/Folder Doesn't Exist" && exit 1; }
		fi
		# Input File Variables
		FILE=${FILEPATH##*/}
		EXTENSION=${FILEPATH##*.}
		if [[ "${EXTENSION}" =~ ^(zip|rar|7z|tar)$ ]]; then
			UNZIP_DIR=${FILE%.*}			# Strip The File Extention With %.*
		fi
		if [[ -d "${FILEPATH}" || "${EXTENSION}" == "" ]]; then
			printf "Directory Detected.\n"
			if find "${FILEPATH}" -maxdepth 1 -type f | grep -v "compatibility.zip" | grep -q ".*.tar$\|.*.zip\|.*.rar\|.*.7z"; then
				printf "Supplied Folder Has Compressed Archive That Needs To Re-Load\n"
				# Set From Download Directory
				ArcPath=$(find "${INPUTDIR}"/ -maxdepth 1 -type f \( -name "*.tar" -o -name "*.zip" -o -name "*.rar" -o -name "*.7z" \) -print | grep -v "compatibility.zip")
				# If Empty, Set From Original Local Folder
				[[ -z "${ArcPath}" ]] && ArcPath=$(find "${FILEPATH}"/ -maxdepth 1 -type f \( -name "*.tar" -o -name "*.zip" -o -name "*.rar" -o -name "*.7z" \) -print | grep -v "compatibility.zip")
				if ! echo "${ArcPath}" | grep -q " "; then
					# Assuming There're Only One Archive To Re-Load And Process
					cd "${PROJECT_DIR}"/ || exit
					( bash "${0}" --mode "${MODE}" "${ArcPath}" ) || exit 1
					exit
				elif echo "${ArcPath}" | grep -q " "; then
					printf "More Than One Archive File Is Available In %s Folder.\nPlease Use Direct Archive Path Along With This Toolkit\n" "${FILEPATH}" && exit 1
				fi
			elif find "${FILEPATH}" -maxdepth 1 -type f | grep ".*system.ext4.tar.*\|.*chunk\|system\/build.prop\|system.new.dat\|system_new.img\|system.img\|system-sign.img\|system.bin\|payload.bin\|.*rawprogram*\|system.sin\|.*system_.*\.sin\|system-p\|super\|UPDATE.APP\|.*.pac\|.*.nb0" | grep -q -v ".*chunk.*\.so$"; then
				printf "Copying Everything Into %s For Further Operations." "${WORK_TMPDIR}"
				cp -a "${FILEPATH}"/* "${WORK_TMPDIR}"/
				unset FILEPATH
			else
				printf "\e[31m BRUH: This type of firmware is not supported.\e[0m\n"
				cd "${PROJECT_DIR}"/ || exit
				rm -rf "${WORK_TMPDIR}" "${OUTDIR}"
				exit 1
			fi
		fi
	fi

	cd "${PROJECT_DIR}"/ || exit

	# Function for Extracting Super Images
	function superimage_extract() {
		if [ -f super.img ]; then
			echo "Extracting Partitions from the Super Image..."
			${SIMG2IMG} super.img super.img.raw 2>/dev/null
		fi
		if [[ ! -s super.img.raw ]] && [ -f super.img ]; then
			mv super.img super.img.raw
		fi
		for partition in $PARTITIONS; do
			($LPUNPACK --partition="$partition"_a super.img.raw || $LPUNPACK --partition="$partition" super.img.raw) 2>/dev/null
			if [ -f "$partition"_a.img ]; then
				mv "$partition"_a.img "$partition".img
			else
				foundpartitions=$(echo "$ARCHIVE_LISTING" | rev | gawk '{ print $1 }' | rev | grep -E "(^|/)${partition}\.img$")
				${BIN_7ZZ} e -y "${FILEPATH}" $foundpartitions dummypartition 2>/dev/null >> $WORK_TMPDIR/zip.log
			fi
		done
		rm -rf super.img.raw
	}

	# Cache archive listing once — avoids re-reading the archive on every check
	if [[ -f "${FILEPATH}" ]]; then
		ARCHIVE_LISTING=$(${BIN_7ZZ} l -ba "${FILEPATH}" 2>/dev/null)
	else
		ARCHIVE_LISTING=""
	fi

	# Keep low-level firmware images, flashing metadata and flashing tools out of dump cleanup.
	LOWLEVEL_DIR="${OUTDIR}/firmware"
	METADATA_DIR="${OUTDIR}/metadata"
	FLASHING_DIR="${OUTDIR}/flashing"
	LOWLEVEL_REGEX='(^|/)(preloader[^/]*\.(img|bin)|(lk|tee|tz|scp|sspm|mcupm|gpueb|vcp|ccu|dpm|efuse|gz|mvpu_algo|pi_img|spmfw|tranfs|apusys|md1img|md1dsp|modem|logo|mcf_ota[^/]*|super_empty|vbmeta_system|vbmeta_vendor|tkv|vendor_boot-debug)\.img)$'
	DLKM_REGEX='(^|/)[A-Za-z0-9_]*dlkm[^/]*\.img$'
	METADATA_REGEX='(^|/)(APDB[^/]*|MDDB[^/]*|PGPT[^/]*|[^/]*Android_scatter\.(txt|xml)|[^/]*scatter_checksum\.xml|Open_scatter\.xml|partition_info\.json|version\.csv|tool_custom\.ini|installed-files-[^/]*\.txt|[^/]*\.map)$'
	FLASHING_REGEX='(^|/)(DA_BR\.bin|flash\.(xml|xsd))$'

	preserve_archive_group() {
		local regex="$1" dest="$2" label="$3"
		[[ -f "${FILEPATH}" && -n "${ARCHIVE_LISTING}" && -n "${BIN_7ZZ}" ]] || return 0
		local entries=() entry
		while IFS= read -r entry; do
			[[ -n "${entry}" ]] && entries+=("${entry}")
		done < <(printf '%s\n' "${ARCHIVE_LISTING}" | gawk '{print $NF}' | grep -E "${regex}" | gawk '{base=$0; sub(/.*\//, "", base); if (!seen[base]++) print $0}')
		[[ ${#entries[@]} -gt 0 ]] || return 0
		mkdir -p "${dest}" 2>/dev/null
		printf "Preserving %s files...\n" "${label}"
		"${BIN_7ZZ}" e -y -o"${dest}" -- "${FILEPATH}" "${entries[@]}" >/dev/null 2>&1 || true
	}

	preserve_archive_group "${LOWLEVEL_REGEX}" "${LOWLEVEL_DIR}" "low-level firmware"
	preserve_archive_group "${DLKM_REGEX}" "${OUTDIR}" "DLKM firmware"
	preserve_archive_group "${METADATA_REGEX}" "${METADATA_DIR}" "flashing metadata"
	preserve_archive_group "${FLASHING_REGEX}" "${FLASHING_DIR}" "flashing tools"
	# Drop empty placeholder metadata maps (e.g. unused Transsion region maps)
	[[ -d "${METADATA_DIR}" ]] && find "${METADATA_DIR}" -maxdepth 1 -type f -size 0 -name '*.map' -delete

	printf "Extracting firmware on: %s\n" "${OUTDIR}"
	cd "${WORK_TMPDIR}"/ || exit

	# Oppo .ozip Check
	if [[ $(head -c12 "${FILEPATH}" 2>/dev/null | tr -d '\0') == "OPPOENCRYPT!" ]] || [[ "${EXTENSION}" == "ozip" ]]; then
		printf "Oppo/Realme ozip Detected.\n"
		stage_input_file
		printf "Decrypting ozip And Making A Zip...\n"
		python3 "${OZIPDECRYPT}" "${WORK_TMPDIR}"/"${FILE}"
		reset_inputdir
		if [[ -f "${FILE%.*}".zip ]]; then
			mv "${FILE%.*}".zip "${INPUTDIR}"/
		elif [[ -d "${WORK_TMPDIR}"/out ]]; then
			mv "${WORK_TMPDIR}"/out/* "${INPUTDIR}"/
		fi
		rm -rf "${WORK_TMPDIR:?}"/*
		printf "Re-Loading The Decrypted Content.\n"
		reload_and_rerun "${PROJECT_DIR}/input/" "${INPUTDIR}/${FILE%.*}.zip"
	fi
	# Oneplus .ops Check
	if echo "$ARCHIVE_LISTING" | grep -q ".*.ops" 2>/dev/null; then
		printf "Oppo/Oneplus ops Firmware Detected Extracting...\n"
		foundops=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep ".*.ops")
		${BIN_7ZZ} e -y -- "${FILEPATH}" "${foundops}" */"${foundops}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		mkdir -p "${INPUTDIR}" 2>/dev/null && rm -rf -- "${INPUTDIR:?}"/* 2>/dev/null
		mv "$(echo "${foundops}" | gawk -F['/'] '{print $NF}')" "${INPUTDIR}"/

		printf "Reloading the extracted OPS\n"
		cd "${PROJECT_DIR}"/ || exit
		( bash "${0}" --mode "${MODE}" "${PROJECT_DIR}/input/${foundops}" 2>/dev/null) || exit 1
		exit
	fi
	if [[ "${EXTENSION}" == "ops" ]]; then
		printf "Oppo/Oneplus ops Detected.\n"
		stage_input_file
		printf "Decrypting ops & extracing...\n"
		python3 "${OPSDECRYPT}" decrypt "${WORK_TMPDIR}"/"${FILE}"
		reset_inputdir
		mv "${WORK_TMPDIR}"/extract/* "${INPUTDIR}"/
		rm -rf "${WORK_TMPDIR:?}"/*
		printf "Re-Loading The Decrypted Content.\n"
		reload_and_rerun "${PROJECT_DIR}/input/" "${INPUTDIR}/${FILE%.*}.zip"
	fi
	# Oppo .ofp Check
	if echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep -q ".*.ofp" 2>/dev/null; then
		printf "Oppo ofp Detected.\n"
		foundofp=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep ".*.ofp")
		${BIN_7ZZ} e -y -- "${FILEPATH}" "${foundofp}" */"${foundofp}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		mkdir -p "${INPUTDIR}" 2>/dev/null && rm -rf -- "${INPUTDIR:?}"/* 2>/dev/null
		mv "$(echo "${foundofp}" | gawk -F['/'] '{print $NF}')" "${INPUTDIR}"/

		printf "Reloading the extracted OFP\n"
		cd "${PROJECT_DIR}"/ || exit
		( bash "${0}" --mode "${MODE}" "${PROJECT_DIR}/input/${foundofp}" 2>/dev/null) || exit 1
		exit
	fi
	if [[ "${EXTENSION}" == "ofp" ]]; then
		printf "Oppo ofp Detected.\n"
		stage_input_file
		printf "Decrypting ofp & extracing...\n"
		python3 "$OFP_QC_DECRYPT" "${WORK_TMPDIR}"/"${FILE}" out
		if [[ ! -f "${WORK_TMPDIR}"/out/boot.img || ! -f "${WORK_TMPDIR}"/out/userdata.img ]]; then
			python3 "$OFP_MTK_DECRYPT" "${WORK_TMPDIR}"/"${FILE}" out
			if [[ ! -f "${WORK_TMPDIR}"/out/boot.img || ! -f "${WORK_TMPDIR}"/out/userdata.img ]]; then
				printf "ofp decryption error.\n" && exit 1
			fi
		fi
		reset_inputdir
		if [[ -d "${WORK_TMPDIR}"/out ]]; then
			mv "${WORK_TMPDIR}"/out/* "${INPUTDIR}"/
		fi
		rm -rf "${WORK_TMPDIR:?}"/*
		printf "Re-Loading The Decrypted Contents.\n"
		reload_and_rerun "${PROJECT_DIR}/input/"
	fi
	# Xiaomi .tgz Check
	if [[ "${FILE##*.}" == "tgz" || "${FILE#*.}" == "tar.gz" ]]; then
		printf "Xiaomi gzipped tar archive found.\n"
		mkdir -p "${INPUTDIR}" 2>/dev/null
		if [[ -f "${INPUTDIR}"/"${FILE}" ]]; then
			tar xzvf "${INPUTDIR}"/"${FILE}" -C "${INPUTDIR}"/ --transform='s/.*\///'
			rm -rf -- "${INPUTDIR:?}"/"${FILE}"
		elif [[ -f "${FILEPATH}" ]]; then
			tar xzvf "${FILEPATH}" -C "${INPUTDIR}"/ --transform='s/.*\///'
		fi
		find "${INPUTDIR}"/ -type d -empty -delete     # Delete Empth Folder Leftover
		rm -rf "${WORK_TMPDIR:?}"/*
		printf "Re-Loading The Extracted Contents.\n"
		reload_and_rerun "${PROJECT_DIR}/input/"
	fi
	# LG KDZ Check
	if echo "${FILEPATH}" | grep -q ".*.kdz" || [[ "${EXTENSION}" == "kdz" ]]; then
		printf "LG KDZ Detected.\n"
		# Either Move Downloaded/Re-Loaded File Or Copy Local File
		mv -f "${INPUTDIR}"/"${FILE}" "${WORK_TMPDIR}"/ 2>/dev/null || cp -a "${FILEPATH}" "${WORK_TMPDIR}"/
		python3 "${KDZ_EXTRACT}" -f "${FILE}" -x -o "./" 2>/dev/null
		DZFILE=$(ls -- *.dz)
		printf "Extracting All Partitions As Individual Images.\n"
		python3 "${DZ_EXTRACT}" -f "${DZFILE}" -s -o "./" 2>/dev/null
		rm -f "${WORK_TMPDIR}"/"${FILE}" "${WORK_TMPDIR}"/"${DZFILE}" 2>/dev/null
		# dzpartitions="gpt_main persist misc metadata vendor system system_other product userdata gpt_backup tz boot dtbo vbmeta cust oem odm factory modem NON-HLOS"
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*.image" | while read -r i; do mv "${i}" "${i/.image/.img}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*_a.img" | while read -r i; do mv "${i}" "${i/_a.img/.img}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*_b.img" -exec rm -rf {} \;
	fi
	# HTC RUU Check
	if echo "${FILEPATH}" | grep -i "^ruu_" | grep -q -i "exe$" || [[ "${EXTENSION}" == "exe" ]]; then
		printf "HTC RUU Detected.\n"
		# Either Move Downloaded/Re-Loaded File Or Copy Local File
		mv -f "${INPUTDIR}"/"${FILE}" "${WORK_TMPDIR}"/ || cp -a "${FILEPATH}" "${WORK_TMPDIR}"/
		printf "Extracting System And Firmware Partitions...\n"
		"${RUUDECRYPT}" -s "${FILE}" 2>/dev/null
		"${RUUDECRYPT}" -f "${FILE}" 2>/dev/null
		find "${WORK_TMPDIR}"/OUT* -name "*.img" -exec mv {} "${WORK_TMPDIR}"/ \;
	fi

	# Amlogic upgrade package (AML) Check
	if [[ $(echo "$ARCHIVE_LISTING" | grep -i aml) ]]; then
		echo "AML Detected"
		cp "${FILEPATH}" "${WORK_TMPDIR}"
		FILE="${WORK_TMPDIR}/$(basename "${FILEPATH}")"
		${BIN_7ZZ} e -y "${FILEPATH}" >> "${WORK_TMPDIR}"/zip.log
		"${AML_EXTRACT}" $(find . -type f -name "*aml*.img")
		rename 's/.PARTITION$/.img/' *.PARTITION
		rename 's/_aml_dtb.img$/dtb.img/' *.img
		rename 's/_a.img/.img/' *.img
		if [[ -f super.img ]]; then
			superimage_extract || exit 1
		fi
		for partition in $PARTITIONS; do
			[[ -e "${WORK_TMPDIR}/${partition}.img" ]] && mv "${WORK_TMPDIR}/${partition}.img" "${OUTDIR}/${partition}.img"
		done
		rm -rf "${WORK_TMPDIR:?}"
	fi

	# Extract & Move Raw Otherpartitons To OUTDIR
	if [[ -f "${FILEPATH}" ]]; then
		for otherpartition in ${OTHERPARTITIONS}; do
			filename=${otherpartition%:*} && outname=${otherpartition#*:}
			if echo "$ARCHIVE_LISTING" | grep -q "${filename}"; then
				printf "%s Detected For %s\n" "${filename}" "${outname}"
				foundfile=$(echo "$ARCHIVE_LISTING" | grep "${filename}" | awk '{print $NF}')
				${BIN_7ZZ} e -y -- "${FILEPATH}" "${foundfile}" */"${foundfile}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
				output=$(ls -- "${filename}"* 2>/dev/null)
				[[ ! -e "${WORK_TMPDIR}"/"${outname}".img ]] && mv "${output}" "${WORK_TMPDIR}"/"${outname}".img
				"${SIMG2IMG}" "${WORK_TMPDIR}"/"${outname}".img "${OUTDIR}"/"${outname}".img 2>/dev/null
				[[ ! -s "${OUTDIR}"/"${outname}".img && -f "${WORK_TMPDIR}"/"${outname}".img ]] && mv "${outname}".img "${OUTDIR}"/"${outname}".img
			fi
		done
	fi

	# Extract/Put Image/Extra Files In WORK_TMPDIR
	if echo "$ARCHIVE_LISTING" | grep -q "system.new.dat" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system.new.dat*" -print | wc -l) -ge 1 ]]; then
		printf "A-only DAT-Formatted OTA detected.\n"
		for partition in $PARTITIONS; do
			${BIN_7ZZ} e -y "${FILEPATH}" ${partition}.new.dat* ${partition}.transfer.list ${partition}.img 2>/dev/null >> ${WORK_TMPDIR}/zip.log
			${BIN_7ZZ} e -y "${FILEPATH}" ${partition}.*.new.dat* ${partition}.*.transfer.list ${partition}.*.img 2>/dev/null >> ${WORK_TMPDIR}/zip.log
			rename 's/(\w+)\.(\d+)\.(\w+)/$1.$3/' *
			# For Oplus A-only OTAs, eg OnePlus Nord 2. Regex matches the 8 digits of Oplus NV ID (prop ro.build.oplus_nv_id) to remove them.
			# hello@world:~/test_regex# rename -n 's/(\w+)\.(\d+)\.(\w+)/$1.$3/' *
			# rename(my_bigball.00011011.new.dat.br, my_bigball.new.dat.br)
			# rename(my_bigball.00011011.patch.dat, my_bigball.patch.dat)
			# rename(my_bigball.00011011.transfer.list, my_bigball.transfer.list)
			if [[ -f ${partition}.new.dat.1 ]]; then
				cat ${partition}.new.dat.{0..999} 2>/dev/null >> ${partition}.new.dat
				rm -rf ${partition}.new.dat.{0..999}
			fi
			ls | grep "\.new\.dat" | while read i; do
				line=$(echo "$i" | cut -d"." -f1)
				if [[ $(echo "$i" | grep "\.dat\.xz") ]]; then
					${BIN_7ZZ} e -y "$i" 2>/dev/null >> ${WORK_TMPDIR}/zip.log
					rm -rf "$i"
				fi
				if [[ $(echo "$i" | grep "\.dat\.br") ]]; then
					echo "Converting brotli ${partition} dat to normal"
					brotli -d "$i"
					rm -f "$i"
				fi
				echo "Extracting ${partition}"
				python3 ${SDAT2IMG} ${line}.transfer.list ${line}.new.dat "${OUTDIR}"/${line}.img > ${WORK_TMPDIR}/extract.log
				rm -rf ${line}.transfer.list ${line}.new.dat
			done
		done
	elif echo "$ARCHIVE_LISTING" | grep rawprogram || [[ $(find "${WORK_TMPDIR}" -type f -name "*rawprogram*" | wc -l) -ge 1 ]]; then
		echo "QFIL Detected"
		rawprograms=$(echo "$ARCHIVE_LISTING" | gawk '{ print $NF }' | grep rawprogram)
		${BIN_7ZZ} e -y ${FILEPATH} $rawprograms 2>/dev/null >> ${WORK_TMPDIR}/zip.log
		for partition in $PARTITIONS; do
			partitionsonzip=$(echo "$ARCHIVE_LISTING" | gawk '{ print $NF }' | grep $partition)
			if [[ ! $partitionsonzip == "" ]]; then
				${BIN_7ZZ} e -y ${FILEPATH} $partitionsonzip 2>/dev/null >> ${WORK_TMPDIR}/zip.log
				if [[ ! -f "$partition.img" ]]; then
					if [[ -f "$partition.raw.img" ]]; then
						mv "$partition.raw.img" "$partition.img"
					else
						rawprogramsfile=rawprogram_unsparse0.xml
						"${PACKSPARSEIMG}" -t $partition -x $rawprogramsfile > ${WORK_TMPDIR}/extract.log
						mv "$partition.raw" "$partition.img"
					fi
				fi
			fi
		done
		if [[ -f super.img ]]; then
			superimage_extract || exit 1
		fi
	elif echo "$ARCHIVE_LISTING" | grep -q ".*.nb0" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "*.nb0*" | wc -l) -ge 1 ]]; then
		printf "nb0-Formatted Firmware Detected.\n"
		if [[ -f "${FILEPATH}" ]]; then
			to_extract=$(echo "$ARCHIVE_LISTING" | grep ".*.nb0" | gawk '{print $NF}')
			${BIN_7ZZ} e -y -- "${FILEPATH}" "${to_extract}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		else
			find "${WORK_TMPDIR}" -type f -name "*.nb0*" -exec mv {} . \; 2>/dev/null
		fi
		"${NB0_EXTRACT}" "${to_extract}" "${WORK_TMPDIR}"
	elif echo "$ARCHIVE_LISTING" | grep system | grep chunk | grep -q -v ".*\.so$" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "*system*chunk*" | wc -l) -ge 1 ]]; then
		printf "Chunk Detected.\n"
		for partition in ${PARTITIONS}; do
			if [[ -f "${FILEPATH}" ]]; then
				foundpartitions=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep ${partition}.img)
				${BIN_7ZZ} e -y -- "${FILEPATH}" *${partition}*chunk* */*${partition}*chunk* "${foundpartitions}" dummypartition 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
			else
				find "${WORK_TMPDIR}" -type f -name "*${partition}*chunk*" -exec mv {} . \; 2>/dev/null
				find "${WORK_TMPDIR}" -type f -name "*${partition}*.img" -exec mv {} . \; 2>/dev/null
			fi
			rm -f -- *"${partition}"_b*
			rm -f -- *"${partition}"_other*
			romchunk=$(find . -maxdepth 1 -type f -name "*${partition}*chunk*" | cut -d'/' -f'2-' | sort)
			if echo "${romchunk}" | grep -q "sparsechunk"; then
				if [[ ! -f "${partition}".img ]]; then
					"${SIMG2IMG}" *${partition}*chunk* "${partition}".img.raw 2>/dev/null
					mv ${partition}.img.raw ${partition}.img
				fi
				rm -rf -- *${partition}*chunk* 2>/dev/null
			fi
		done
	elif echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep -q "system_new.img\|^system.img\|\/system.img\|\/system_image.emmc.img\|^system_image.emmc.img" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system*.img" | wc -l) -ge 1 ]]; then
		printf "Image File detected.\n"
		if [[ -f "${FILEPATH}" ]]; then
			${BIN_7ZZ} x -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		fi
		for f in "${WORK_TMPDIR}"/*; do detox -r "${f}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*_image.emmc.img" | while read -r i; do mv "${i}" "${i/_image.emmc.img/.img}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*_new.img" | while read -r i; do mv "${i}" "${i/_new.img/.img}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*.img.ext4" | while read -r i; do mv "${i}" "${i/.img.ext4/.img}" 2>/dev/null; done
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*.img" -exec mv {} . \;	# move .img in sub-dir to ${WORK_TMPDIR}
		### Keep some files, add script here to retain them
		find "${WORK_TMPDIR}" -type f -iname "*Android_scatter.txt" -exec mv {} "${OUTDIR}"/ \;
		find "${WORK_TMPDIR}" -type f -iname "*Android_scatter.xml" -exec mv {} "${OUTDIR}"/ \;
		find "${WORK_TMPDIR}" -type f -iname "DA_BR.bin" -exec sh -c '
			mkdir -p "${0}/download_agent"
			mv "$1" "${0}/download_agent/"
			' "${OUTDIR}" {} \;
		find "${WORK_TMPDIR}" -type f -iname "*Release_Note.txt" -exec mv {} "${OUTDIR}"/ \;
		find "${WORK_TMPDIR}" -type f ! -name "*img*" -exec rm -rf {} \;	# delete other files
		find "${WORK_TMPDIR}" -maxdepth 3 -type f -name "*.img" -exec mv {} . \; 2>/dev/null
	elif echo "$ARCHIVE_LISTING" | grep -q "system.sin\|.*system_.*\.sin" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system*.sin" | wc -l) -ge 1 ]]; then
		printf "sin Image Detected.\n"
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} x -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		# Remove Unnecessary Filename Part
		to_remove=$(find . -type f | grep ".*boot_.*\.sin" | gawk '{print $NF}' | sed -e 's/boot_\(.*\).sin/\1/')
		[[ -z "$to_remove" ]] && to_remove=$(find . -type f | grep ".*cache_.*\.sin" | gawk '{print $NF}' | sed -e 's/cache_\(.*\).sin/\1/')
		[[ -z "$to_remove" ]] && to_remove=$(find . -type f | grep ".*vendor_.*\.sin" | gawk '{print $NF}' | sed -e 's/vendor_\(.*\).sin/\1/')
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*.sin" -exec mv {} . \;	# move .img in sub-dir to ${WORK_TMPDIR}
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*_${to_remove}.sin" | while read -r i; do mv "${i}" "${i/_${to_remove}.sin/.sin}" 2>/dev/null; done	# proper names
		"${UNSIN}" -d "${WORK_TMPDIR}"
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*.ext4" | while read -r i; do mv "${i}" "${i/.ext4/.img}" 2>/dev/null; done	# proper names
		foundsuperinsin=$(find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "super_*.img")
		if [[ -n "$foundsuperinsin" ]]; then
			mv "${WORK_TMPDIR}"/super_*.img "${WORK_TMPDIR}/super.img"
			echo "super image inside a sin detected"
			superimage_extract || exit 1
		fi
	elif echo "$ARCHIVE_LISTING" | grep ".pac$" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "*.pac" | wc -l) -ge 1 ]]; then
		printf "pac Detected.\n"
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} x -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		for f in "${WORK_TMPDIR}"/*; do detox -r "${f}"; done
		pac_list=$(find . -type f -name "*.pac" | cut -d'/' -f'2-' | sort)
		for file in ${pac_list}; do
			python3 "${PACEXTRACTOR}" "${file}" $(pwd)
		done
		if [[ -f super.img ]]; then
			superimage_extract || exit 1
		fi
	elif echo "$ARCHIVE_LISTING" | grep -q "system.bin" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system.bin" | wc -l) -ge 1 ]]; then
		printf "bin Images Detected\n"
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} x -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*.bin" -exec mv {} . \;	# move .img in sub-dir to ${WORK_TMPDIR}
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*.bin" | while read -r i; do mv "${i}" "${i/\.bin/.img}" 2>/dev/null; done	# proper names
	elif echo "$ARCHIVE_LISTING" | grep -q "system-p" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system-p*" | wc -l) -ge 1 ]]; then
		printf "P-Suffix Images Detected\n"
		for partition in ${PARTITIONS}; do
			if [[ -f "${FILEPATH}" ]]; then
				foundpartitions=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep "${partition}-p")
				${BIN_7ZZ} e -y -- "${FILEPATH}" "${foundpartitions}" dummypartition 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
			else
				foundpartitions=$(find . -type f -name "*${partition}-p*" | cut -d'/' -f'2-')
			fi
		[[ -n "${foundpartitions}" ]] && mv "$(ls "${partition}"-p*)" "${partition}".img
		done
	elif echo "$ARCHIVE_LISTING" | grep -q "system-sign.img" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "system-sign.img" | wc -l) -ge 1 ]]; then
		printf "Signed Images Detected\n"
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} x -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		for f in "${WORK_TMPDIR}"/*; do detox -r "${f}"; done
		for partition in ${PARTITIONS}; do
			[[ -e "${WORK_TMPDIR}"/"${partition}".img ]] && mv "${WORK_TMPDIR}"/"${partition}".img "${OUTDIR}"/"${partition}".img
		done
		find "${WORK_TMPDIR}" -mindepth 2 -type f -name "*-sign.img" -exec mv {} . \;	# move .img in sub-dir to ${WORK_TMPDIR}
		find "${WORK_TMPDIR}" -type f ! -name "*-sign.img" -exec rm -rf {} \;	# delete other files
		find "${WORK_TMPDIR}" -maxdepth 1 -type f -name "*-sign.img" | while read -r i; do mv "${i}" "${i/-sign.img/.img}" 2>/dev/null; done	# proper .img names
		sign_list=$(find . -maxdepth 1 -type f -name "*.img" | cut -d'/' -f'2-' | sort)
		for file in ${sign_list}; do
			rm -rf "${WORK_TMPDIR}"/x.img >/dev/null 2>&1
			MAGIC=$(head -c4 "${WORK_TMPDIR}"/"${file}" | tr -d '\0')
			if [[ "${MAGIC}" == "SSSS" ]]; then
				printf "Cleaning %s with SSSS header\n" "${file}"
				# This Is For little_endian Arch
				offset_low=$(od -A n -x -j 60 -N 2 "${WORK_TMPDIR}"/"${file}" | sed 's/ //g')
				offset_high=$(od -A n -x -j 62 -N 2 "${WORK_TMPDIR}"/"${file}" | sed 's/ //g')
				offset_low=0x${offset_low:0-4}
				offset_high=0x${offset_high:0-4}
				offset_low=$(printf "%d" "${offset_low}")
				offset_high=$(printf "%d" "${offset_high}")
				offset=$((65536*offset_high+offset_low))
				dd if="${WORK_TMPDIR}"/"${file}" of="${WORK_TMPDIR}"/x.img iflag=count_bytes,skip_bytes bs=8192 skip=64 count=${offset} >/dev/null 2>&1
			else	# Header With BFBF Magic Or Another Unknowed Header
				dd if="${WORK_TMPDIR}"/"${file}" of="${WORK_TMPDIR}"/x.img bs=$((0x4040)) skip=1 >/dev/null 2>&1
			fi
		done
	elif [[ $(echo "$ARCHIVE_LISTING" | grep "super.img") ]]; then
		echo "Super Image detected"
		foundsupers=$(echo "$ARCHIVE_LISTING" | gawk '{ print $NF }' | grep "super.img")
		# Check for duplicate super.img names (root + subfolder) that need merging
		super_name_count=$(echo "$foundsupers" | awk -F/ '{print $NF}' | sort | uniq -c | awk '{print $1}' | sort -nr | head -1)
		if [[ "$super_name_count" -gt 1 ]]; then
			echo "Multiple super.img images detected ($super_name_count)"
			# Extract root super.img
			root_sup=$(echo "$foundsupers" | grep -v "/" | head -1)
			sub_supers=$(echo "$foundsupers" | grep "/")
			${BIN_7ZZ} e -y -- "${FILEPATH}" "${root_sup:-$(echo "$foundsupers" | head -1)}" dummypartition 2>/dev/null >> ${WORK_TMPDIR}/zip.log
			# Extract subfolder entries with paths preserved
			if [[ -n "$sub_supers" ]]; then
				${BIN_7ZZ} x -y -- "${FILEPATH}" ${sub_supers} dummypartition 2>/dev/null >> ${WORK_TMPDIR}/zip.log
			fi
			# Follow manual extract_super logic
			if [[ -f super.img ]]; then
				extra=$(find . -maxdepth 2 -mindepth 2 -type f -name "super.img" -print -quit)
				if [[ -n "$extra" ]]; then
					echo "Merging super.img with $extra..."
					"${SIMG2IMG}" super.img "$extra" super.raw || {
						echo "simg2img merge failed, using single super.img"
						mv super.img super.raw
					}
					rm -f super.img "$extra"
				else
					"${SIMG2IMG}" super.img super.raw 2>/dev/null || mv super.img super.raw
					rm -f super.img
				fi
			fi
			# Extract partitions from super.raw
			if [[ -f super.raw ]]; then
				echo "Extracting partitions from super.raw..."
				for partition in $PARTITIONS; do
					($LPUNPACK --partition="$partition"_a super.raw || $LPUNPACK --partition="$partition" super.raw) 2>/dev/null
					if [ -f "$partition"_a.img ]; then
						mv "$partition"_a.img "$partition".img
					fi
				done
				rm -f super.raw
			fi
			# Clean empty dirs from path extraction
			find . -type d -empty -delete 2>/dev/null
		else
			${BIN_7ZZ} e -y -- "${FILEPATH}" ${foundsupers} dummypartition 2>/dev/null >> ${WORK_TMPDIR}/zip.log
			superchunk=$(ls | grep chunk | grep super | sort)
			if [[ $(echo "$superchunk" | grep "sparsechunk") ]]; then
				"${SIMG2IMG}" $(echo "$superchunk" | tr '\n' ' ') super.img.raw 2>/dev/null
				rm -rf *super*chunk*
			fi
			superimage_extract || exit 1
		fi
	elif [[ $(find "${WORK_TMPDIR}" -type f -name "super*.*img" | wc -l) -ge 1 ]]; then
		echo "Super Image Detected"
		if [[ -f "${FILEPATH}" ]]; then
			foundsupers=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep "super.*img")
			${BIN_7ZZ} e -y -- "${FILEPATH}" "${foundsupers}" dummypartition 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		fi
		splitsupers=$(ls | grep -oP "super.[0-9].+.img")
		if [[ ! -z "${splitsupers}" ]]; then
			printf "Creating super.img.raw ...\n"
			"${SIMG2IMG}" ${splitsupers} super.img.raw 2>/dev/null
			rm -rf -- ${splitsupers}
		fi
		superchunk=$(find . -maxdepth 1 -type f -name "*super*chunk*" | cut -d'/' -f'2-' | sort)
		if echo "${superchunk}" | grep -q "sparsechunk"; then
			printf "Creating super.img.raw ...\n"
			"${SIMG2IMG}" ${superchunk} super.img.raw 2>/dev/null
			rm -rf -- *super*chunk*
		fi
		superimage_extract || exit 1
	elif echo "$ARCHIVE_LISTING" | grep tar.md5 | gawk '{print $NF}' | grep -q AP_ 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "*AP_*tar.md5" | wc -l) -ge 1 ]]; then
		printf "AP tarmd5 Detected\n"
		#mv -f "${FILEPATH}" "${WORK_TMPDIR}"/
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} e -y "${FILEPATH}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		printf "Extracting Images...\n"
		for i in *.tar.md5; do
			[[ -f "${i}" ]] || continue
			tar -xf "${i}" || exit 1
			rm -fv "${i}" || exit 1
			printf "Extracted %s\n" "${i}"
		done
		[[ $(ls *.lz4 2>/dev/null) ]] && {
			printf "Extracting lz4 Archives...\n"
			for f in *.lz4; do
				[[ -f "${f}" ]] || continue
				lz4 -dc "${f}" > "${f/.lz4/}" || exit 1
				rm -fv "${f}" || exit 1
				printf "Extracted %s\n" "${f}"
			done
		}
		for samsung_ext4_img_files in $(find -maxdepth 1 -type f -name \*.ext4 -printf '%P\n'); do
			mv -v "$samsung_ext4_img_files" "${samsung_ext4_img_files%%.ext4}"
		done
		if [[ -f super.img ]]; then
			superimage_extract || exit 1
		fi
		if [[ ! -f system.img ]]; then
			printf "Extract failed\n"
			rm -rf "${WORK_TMPDIR}" && exit 1
		fi
	elif echo "$ARCHIVE_LISTING" | grep -q payload.bin 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "payload.bin" | wc -l) -ge 1 ]]; then
		printf "AB OTA Payload Detected\n"
		${PAYLOAD_EXTRACTOR} -c "$(nproc --all)" -o "${WORK_TMPDIR}" "${FILEPATH}" >/dev/null
	elif echo "$ARCHIVE_LISTING" | grep ".*.rar\|.*.zip\|.*.7z\|.*.tar$" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f \( -name "*.rar" -o -name "*.zip" -o -name "*.7z" -o -name "*.tar" \) | wc -l) -ge 1 ]]; then
		printf "Rar/Zip/7Zip/Tar Archived Firmware Detected\n"
		if [[ -f "${FILEPATH}" ]]; then
			mkdir -p "${WORK_TMPDIR}"/"${UNZIP_DIR}" 2>/dev/null
			${BIN_7ZZ} e -y "${FILEPATH}" -o"${WORK_TMPDIR}"/"${UNZIP_DIR}"  >> "${WORK_TMPDIR}"/zip.log
			for f in "${WORK_TMPDIR}"/"${UNZIP_DIR}"/*; do detox -r "${f}" 2>/dev/null; done
		fi
		zip_list=$(find ./"${UNZIP_DIR}" -type f -size +300M \( -name "*.rar" -o -name "*.zip" -o -name "*.7z" -o -name "*.tar" \) | cut -d'/' -f'2-' | sort)
		mkdir -p "${INPUTDIR}" 2>/dev/null
		rm -rf "${INPUTDIR:?}"/* 2>/dev/null
		for file in ${zip_list}; do
			mv "${WORK_TMPDIR}"/"${file}" "${INPUTDIR}"/
			rm -rf "${WORK_TMPDIR:?}"/*
			cd "${PROJECT_DIR}"/ || exit
			( bash "${0}" --mode "${MODE}" "${INPUTDIR}"/"${file}" ) || exit 1
			exit
		done
		rm -rf "${WORK_TMPDIR:?}"/"${UNZIP_DIR}"
	elif echo "$ARCHIVE_LISTING" | grep -q "UPDATE.APP" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "UPDATE.APP") ]]; then
		printf "Huawei UPDATE.APP Detected\n"
		[[ -f "${FILEPATH}" ]] && ${BIN_7ZZ} x "${FILEPATH}" UPDATE.APP 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
		find "${WORK_TMPDIR}" -type f -name "UPDATE.APP" -exec mv {} . \;
		python3 "${SPLITUAPP}" -f "UPDATE.APP" -l || (
		for partition in ${PARTITIONS}; do
			python3 "${SPLITUAPP}" -f "UPDATE.APP" -l "${partition/.img/}" || printf "%s not found in UPDATE.APP\n" "${partition}"
		done )
		find output/ -type f -name "*.img" -exec mv {} . \;	# Partitions Are Extracted In "output" Folder
		"${SIMG2IMG}" super*.img super.img.raw 2>/dev/null && rm super*.img
		if [[ -f super.img ]]; then
			printf "Creating super.img.raw ...\n"
			"${SIMG2IMG}" super.img super_* super.img.raw 2>/dev/null
			[[ ! -s super.img.raw && -f super.img ]] && mv super.img super.img.raw
		fi
		superimage_extract || exit 1
	elif echo "$ARCHIVE_LISTING" | grep -q "rockchip" 2>/dev/null || [[ $(find "${WORK_TMPDIR}" -type f -name "rockchip") ]]; then
		printf "Rockchip Detected\n"
		${RK_EXTRACT} -unpack "${FILEPATH}" ${WORK_TMPDIR}
		${AFPTOOL_EXTRACT} -unpack ${WORK_TMPDIR}/firmware.img ${WORK_TMPDIR}
		[ -f ${WORK_TMPDIR}/Image/super.img ] && {
			mv ${WORK_TMPDIR}/Image/super.img ${WORK_TMPDIR}/super.img
			cd ${WORK_TMPDIR}
			superimage_extract || exit 1
			cd -
		}
		for partition in $PARTITIONS; do
			[[ -e "${WORK_TMPDIR}/Image/${partition}.img" ]] && mv "${WORK_TMPDIR}/Image/${partition}.img" "${OUTDIR}/${partition}.img"
			[[ -e "${WORK_TMPDIR}/${partition}.img" ]] && mv "${WORK_TMPDIR}/${partition}.img" "${OUTDIR}/${partition}.img"
		done
	fi

	# PAC Archive Check
	if [[ "${EXTENSION}" == "pac" ]]; then
		printf "PAC Archive Detected.\n"
		python3 ${PACEXTRACTOR} ${FILEPATH} $(pwd)
		superimage_extract || exit 1
		exit
	fi

	# $(pwd) == "${WORK_TMPDIR}"

	# Process All otherpartitions From WORK_TMPDIR Now
	for otherpartition in ${OTHERPARTITIONS}; do
		filename=${otherpartition%:*} && outname=${otherpartition#*:}
		output=$(ls -- "${filename}"* 2>/dev/null)
		if [[ -f "${output}" ]]; then
			printf "%s Detected For %s\n" "${output}" "${outname}"
			[[ ! -e "${WORK_TMPDIR}"/"${outname}".img ]] && mv "${output}" "${WORK_TMPDIR}"/"${outname}".img
			"${SIMG2IMG}" "${WORK_TMPDIR}"/"${outname}".img "${OUTDIR}"/"${outname}".img 2>/dev/null
			[[ ! -s "${OUTDIR}"/"${outname}".img && -f "${WORK_TMPDIR}"/"${outname}".img ]] && mv "${outname}".img "${OUTDIR}"/"${outname}".img
		fi
	done

	# Process All partitions From WORK_TMPDIR Now
	for partition in ${PARTITIONS}; do
		if [[ ! -f "${partition}".img ]]; then
			foundpart=$(echo "$ARCHIVE_LISTING" | gawk '{print $NF}' | grep -E "(^|/)${partition}\.img$" 2>/dev/null)
			while IFS= read -r fp; do
				[[ -z "${fp}" ]] && continue
				${BIN_7ZZ} e -y -- "${FILEPATH}" "${fp}" 2>/dev/null >> "${WORK_TMPDIR}"/zip.log
			done <<< "${foundpart}"
		fi
		[[ -f "${partition}".img ]] && "${SIMG2IMG}" "${partition}".img "${OUTDIR}"/"${partition}".img 2>/dev/null
		[[ ! -s "${OUTDIR}"/"${partition}".img && -f "${WORK_TMPDIR}"/"${partition}".img ]] && mv "${WORK_TMPDIR}"/"${partition}".img "${OUTDIR}"/"${partition}".img
		if [[ "${EXT4PARTITIONS}" =~ (^|[[:space:]])"${partition}"($|[[:space:]]) && -f "${OUTDIR}"/"${partition}".img ]]; then
			MAGIC=$(head -c12 "${OUTDIR}"/"${partition}".img | tr -d '\0')
			offset=$(LANG=C grep -aobP -m1 '\x53\xEF' "${OUTDIR}"/"${partition}".img | head -1 | gawk '{print $1 - 1080}')
			if [[ "${MAGIC}" == *"MOTO"* ]]; then
				[[ "$offset" == 128055 ]] && offset=131072
				printf "MOTO header detected on %s in %s\n" "${partition}" "${offset}"
			elif [[ "${MAGIC}" == *"ASUS"* ]]; then
				printf "ASUS header detected on %s in %s\n" "${partition}" "${offset}"
			else
				offset=0
			fi
			if [[ ! "${offset}" == "0" ]]; then
				dd if="${OUTDIR}"/"${partition}".img of="${OUTDIR}"/"${partition}".img-2 ibs=$offset skip=1 2>/dev/null
				mv -f "${OUTDIR}"/"${partition}".img-2 "${OUTDIR}"/"${partition}".img
			fi
		fi
		[[ ! -s "${OUTDIR}"/"${partition}".img && -f "${OUTDIR}"/"${partition}".img ]] && rm "${OUTDIR}"/"${partition}".img
	done

	# Preserve super_*.img chunks in OUTDIR before extraction cleanup
	if compgen -G "super_*.img" > /dev/null; then
		mv super_*.img "${OUTDIR}"/
	fi

	cd "${OUTDIR}"/ || exit
	rm -rf "${WORK_TMPDIR:?}"/*

	# Extract boot.img
	if [[ -f "${OUTDIR}"/boot.img ]]; then
		# Extract dts
		mkdir -p "${OUTDIR}"/bootimg "${OUTDIR}"/bootdts 2>/dev/null
		uvx -q extract-dtb "${OUTDIR}"/boot.img -o "${OUTDIR}"/bootimg >/dev/null
		find "${OUTDIR}"/bootimg -name '*.dtb' -type f | gawk -F'/' '{print $NF}' | while read -r i; do "${DTC}" -q -s -f -I dtb -O dts -o bootdts/"${i/\.dtb/.dts}" bootimg/"${i}"; done 2>/dev/null
		bash "${UNPACKBOOT}" "${OUTDIR}"/boot.img "${OUTDIR}"/boot 2>/dev/null
		python3 "${AVBTOOL}" info_image --image "${OUTDIR}"/boot.img > "${OUTDIR}"/boot/avb.txt 2>/dev/null
		printf "Boot extracted\n"
		# extract-ikconfig
		mkdir -p "${OUTDIR}"/bootRE
		bash "${EXTRACT_IKCONFIG}" "${OUTDIR}"/boot.img > "${OUTDIR}"/bootRE/ikconfig 2> /dev/null
		[[ ! -s "${OUTDIR}"/bootRE/ikconfig ]] && rm -f "${OUTDIR}"/bootRE/ikconfig 2>/dev/null
		# vmlinux-to-elf
		if [[ ! -f "${OUTDIR}"/vendor_boot.img ]]; then
			python3 "${KALLSYMS_FINDER}" "${OUTDIR}"/boot.img > "${OUTDIR}"/bootRE/boot_kallsyms.txt >/dev/null 2>&1
			printf "boot_kallsyms.txt generated\n"
		else
			python3 "${KALLSYMS_FINDER}" "${OUTDIR}"/boot/kernel > "${OUTDIR}"/bootRE/kernel_kallsyms.txt >/dev/null 2>&1
			printf "kernel_kallsyms.txt generated\n"
		fi
		python3 "${VMLINUX2ELF}" "${OUTDIR}"/boot.img "${OUTDIR}"/bootRE/boot.elf >/dev/null 2>&1
		printf "boot.elf generated\n"
		[[ -f "${OUTDIR}"/boot/dtb.img ]] && {
			mkdir -p "${OUTDIR}"/dtbimg 2>/dev/null
			uvx -q extract-dtb "${OUTDIR}"/boot/dtb.img -o "${OUTDIR}"/dtbimg >/dev/null
		}
	fi

	# Extract vendor_boot.img
	if [[ -f "${OUTDIR}"/vendor_boot.img ]]; then
		# Extract dts
		mkdir -p "${OUTDIR}"/vendor_bootimg "${OUTDIR}"/vendor_bootdts 2>/dev/null
		uvx -q extract-dtb "${OUTDIR}"/vendor_boot.img -o "${OUTDIR}"/vendor_bootimg >/dev/null
		find "${OUTDIR}"/vendor_bootimg -name '*.dtb' -type f | gawk -F'/' '{print $NF}' | while read -r i; do "${DTC}" -q -s -f -I dtb -O dts -o vendor_bootdts/"${i/\.dtb/.dts}" vendor_bootimg/"${i}"; done 2>/dev/null
		bash "${UNPACKBOOT}" "${OUTDIR}"/vendor_boot.img "${OUTDIR}"/vendor_boot 2>/dev/null
		printf "Vendor Boot extracted\n"
		# extract-ikconfig
		mkdir -p "${OUTDIR}"/vendor_bootRE
		# vmlinux-to-elf
		python3 "${VMLINUX2ELF}" "${OUTDIR}"/vendor_boot.img "${OUTDIR}"/vendor_bootRE/vendor_boot.elf >/dev/null 2>&1
		printf "vendor_boot.elf generated\n"
		[[ -f "${OUTDIR}"/vendor_boot/dtb.img ]] && {
			mkdir -p "${OUTDIR}"/vendor_dtbimg 2>/dev/null
			uvx -q extract-dtb "${OUTDIR}"/vendor_boot/dtb.img -o "${OUTDIR}"/vendor_dtbimg >/dev/null
		}
	fi

	# Extract init_boot.img
	if [[ -f "${OUTDIR}"/init_boot.img ]]; then
		bash "${UNPACKBOOT}" "${OUTDIR}"/init_boot.img "${OUTDIR}"/init_boot 2>/dev/null
		printf "Init Boot extracted\n"
	fi

	# Extract recovery.img
	if [[ -f "${OUTDIR}"/recovery.img ]]; then
		bash "${UNPACKBOOT}" "${OUTDIR}"/recovery.img "${OUTDIR}"/recovery 2>/dev/null
		printf "Recovery extracted\n"
	fi

	# Extract dtbo
	if [[ -f "${OUTDIR}"/dtbo.img ]]; then
		mkdir -p "${OUTDIR}"/dtbo "${OUTDIR}"/dtbodts 2>/dev/null
		uvx -q extract-dtb "${OUTDIR}"/dtbo.img -o "${OUTDIR}"/dtbo >/dev/null
		find "${OUTDIR}"/dtbo -name '*.dtb' -type f | gawk -F'/' '{print $NF}' | while read -r i; do "${DTC}" -q -s -f -I dtb -O dts -o dtbodts/"${i/\.dtb/.dts}" dtbo/"${i}"; done 2>/dev/null
		printf "dtbo extracted\n"
	fi

	# Extract Partitions (parallel; each erofs image is single-threaded, so run several at once)
	extract_fs_partition() {
		local p="$1"
		local preserve_dlkm=false
		[[ "${p}" =~ dlkm$ ]] && preserve_dlkm=true
		mkdir "$p" 2> /dev/null || rm -rf "${p:?}"/*
		echo "Trying to extract $p partition via fsck.erofs."
		if "${FSCK_EROFS}" --extract="$p" "$p".img > /dev/null 2>&1; then
			if [[ "${preserve_dlkm}" == "true" ]]; then
				: # keep extracted DLKM image at the dump root
			else
				rm -f "$p".img > /dev/null 2>&1
			fi
			return 0
		fi
		# modem is raw (not a filesystem) — leave the .img as-is on erofs failure
		[[ -f "$p.img" && "$p" != "modem" ]] || return 0
		echo "Extraction via fsck.erofs failed, extracting $p partition via 7zz"
		rm -rf "${p}"/*
		if ${BIN_7ZZ} x -snld "$p".img -y -o"$p"/ > /dev/null 2>&1; then
			if [[ "${preserve_dlkm}" == "true" ]]; then
				: # keep extracted DLKM image at the dump root
			else
				rm -fv "$p".img > /dev/null 2>&1
			fi
			return 0
		fi
		echo "Extraction via 7zz failed!"
		local can_sudo=false
		if [[ "${EUID}" -eq 0 ]] || { command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; }; then
			can_sudo=true
		fi
		if [[ "${can_sudo}" == "true" ]]; then
			echo "Couldn't extract $p partition via 7zz. Using mount loop"
			local mount_success=false
			if run_privileged mount -o loop -t auto "$p".img "$p" 2>/dev/null; then
				if mkdir "${p}_" 2>/dev/null; then
					if run_privileged cp -a "${p}/." "${p}_/"; then
						mount_success=true
					fi
				fi
				run_privileged umount "${p}" 2>/dev/null || true
				if [ "$mount_success" = "true" ]; then
					run_privileged cp -a "${p}_/." "${p}/" 2>/dev/null
					run_privileged rm -rf "${p}_" 2>/dev/null
					run_privileged chown -R "$(whoami)" "${p}"/* 2>/dev/null
					chmod -R u+rwX "${p}"/* 2>/dev/null
				else
					run_privileged rm -rf "${p}_" 2>/dev/null
				fi
			fi
		else
			printf "No root/passwordless sudo available; skipping loop mount for %s.\n" "$p"
		fi
		if [ "$mount_success" = "true" ]; then
			if [[ "${preserve_dlkm}" == "true" ]]; then
				: # keep extracted DLKM image at the dump root
			else
				rm -fv "$p".img > /dev/null 2>&1
			fi
		else
			echo "Couldn't extract $p partition. It might use an unsupported filesystem or mounting failed."
			echo "For EROFS: make sure you're using Linux 5.4+ kernel."
			echo "For F2FS: make sure you're using Linux 5.15+ kernel."
		fi
	}

	EROFS_MAXJOBS="${DUMPRX_JOBS:-$(nproc 2>/dev/null || echo 4)}"
	for p in $PARTITIONS; do
		[[ "${p}" =~ ^(boot|init_boot|recovery|dtbo|vendor_boot|tz|vbmeta)$ ]] && continue
		[[ -e "$p.img" ]] || continue
		extract_fs_partition "$p" &
		while (( $(jobs -rp | wc -l) >= EROFS_MAXJOBS )); do wait -n; done
	done
	wait

	# Identify partitions extracted from super_*.img chunks
	if compgen -G "super_*.img" > /dev/null; then
		BASE_TARGET="."
		echo "Extracting and identifying partitions..."

		for i in {2..17}; do
			FILE="super_${i}.img"
			[[ -f "${FILE}" ]] || continue
			"${FSCK_EROFS}" "${FILE}" &>/dev/null || continue

			TEMP_DIR="temp_chunk_${i}"
			rm -rf "${TEMP_DIR}"
			mkdir -p "${TEMP_DIR}"

			if ! "${FSCK_EROFS}" --extract="${TEMP_DIR}" "${FILE}" &>/dev/null; then
				rm -rf "${TEMP_DIR}"
				continue
			fi

			PART_NAME=""

			# vendor_dlkm detection
			if find "${TEMP_DIR}" -type d -path "*/lib/modules/*android*" -print -quit | grep -q .; then
				PART_NAME="system_dlkm"

			# tr_manifest detection
			elif [ "$(find "${TEMP_DIR}" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ] \
				&& [ -f "${TEMP_DIR}/build.prop" ]; then
				PART_NAME="tr_manifest"
			else
				PROP_FILE=""

				if [ -f "${TEMP_DIR}/build.prop" ]; then
					PROP_FILE="${TEMP_DIR}/build.prop"
				elif [ -f "${TEMP_DIR}/etc/build.prop" ]; then
					PROP_FILE="${TEMP_DIR}/etc/build.prop"
				elif [ -f "${TEMP_DIR}/system/build.prop" ]; then
					PROP_FILE="${TEMP_DIR}/system/build.prop"
				fi

				if [ -n "${PROP_FILE}" ]; then
					PART_NAME=$(grep -oP 'ro\.product\.\K[^.]+' "${PROP_FILE}" | head -n 1)
				fi
			fi

			# Fallback if still empty
			[ -n "${PART_NAME}" ] || PART_NAME="unknown"

			# Handle duplicates
			FINAL_PATH="${BASE_TARGET}/${PART_NAME}"
			COUNTER=2
			while [ -d "${FINAL_PATH}" ]; do
				FINAL_PATH="${BASE_TARGET}/${PART_NAME}_${COUNTER}"
				((COUNTER++))
			done

			echo "Chunk ${i} identified as [${PART_NAME}] -> ${FINAL_PATH}"
			mv "${TEMP_DIR}" "${FINAL_PATH}"
		done

		echo "Done. Check '${BASE_TARGET}'."
	fi

	# Preserve low-level firmware images; remove unnecessary image leftovers from OUTDIR
	for q in *.img; do
		if [[ "${q}" =~ ^[A-Za-z0-9_]*dlkm[^.]*\.img$ ]]; then
			# Extracted DLKM images stay at the dump root
			continue
		elif ! [[ "${q}" =~ (boot|recovery|dtbo|tz|vbmeta) ]]; then
			if [[ "${q}" =~ ^(preloader[^.]*|lk|tee|scp|sspm|mcupm|gpueb|vcp|ccu|dpm|efuse|gz|mvpu_algo|pi_img|spmfw|tranfs|apusys|md1img|md1dsp|modem|logo|mcf_ota[^.]*|super_empty|vbmeta_system|vbmeta_vendor|tkv)\.img$ ]]; then
				mkdir -p "${LOWLEVEL_DIR}" 2>/dev/null
				mv -f "${q}" "${LOWLEVEL_DIR}"/ 2>/dev/null || rm -f "${q}"
			else
				rm -f "${q}" 2>/dev/null
			fi
		fi
	done
else
	if [[ ! -d "${OUTDIR}" ]]; then
		printf "\n  \e[1;31;40m \u2620 Error: Output Directory %s Not Found.\e[0m\n\n" "${OUTDIR}"
		exit 1
	fi
	cd "${OUTDIR}"/ || exit
fi

# Do not destroy an existing repository when only regenerating the README or
# running locally; it is only reset before a fresh GitLab/GitHub push.
if [[ "${README_ONLY}" == "false" && ( "${MODE}" == "gitlab" || "${MODE}" == "github" ) ]]; then
	rm -rf "${OUTDIR}"/.git
fi

# Oppo/Realme Devices Have Some Images In A Euclid Folder In Their Vendor and/or System, Extract Those For Props
for dir in "vendor/euclid" "system/system/euclid"; do
	if [[ -d "${dir}" ]]; then
		pushd "${dir}" || exit 1
		for f in *.img; do
			[[ -f "${f}" ]] || continue
			if [[ -n "${BIN_7ZZ}" ]] && "${BIN_7ZZ}" x "${f}" -o"${f/.img/}" >/dev/null 2>&1; then
				rm -f "${f}"
			else
				printf "Could not extract %s/%s; leaving it in place.\n" "${dir}" "${f}"
			fi
		done
		popd || exit 1
	fi
done

# board-info.txt
mkdir -p "${WORK_TMPDIR}"
touch "${WORK_TMPDIR}"/board-info.txt
find "${OUTDIR}"/modem -type f -exec strings {} \; 2>/dev/null | grep "QC_IMAGE_VERSION_STRING=MPSS." | sed "s|QC_IMAGE_VERSION_STRING=MPSS.||g" | cut -c 4- | sed -e 's/^/require version-baseband=/' >> "${WORK_TMPDIR}"/board-info.txt
find "${OUTDIR}"/tz* -type f -exec strings {} \; 2>/dev/null | grep "QC_IMAGE_VERSION_STRING" | sed "s|QC_IMAGE_VERSION_STRING|require version-trustzone|g" >> "${WORK_TMPDIR}"/board-info.txt
if [ -e "${OUTDIR}"/vendor/build.prop ]; then
	strings "${OUTDIR}"/vendor/build.prop | grep "ro.vendor.build.date.utc" | sed "s|ro.vendor.build.date.utc|require version-vendor|g" >> "${WORK_TMPDIR}"/board-info.txt
fi
sort -u < "${WORK_TMPDIR}"/board-info.txt > "${OUTDIR}"/board-info.txt

# set variables
[[ $(find "$(pwd)"/system "$(pwd)"/system/system "$(pwd)"/vendor "$(pwd)"/*product -maxdepth 2 -type f -name "build*.prop" 2>/dev/null | sort -u | gawk '{print $NF}') ]] || { printf "No system/vendor/product build*.prop found, pushing cancelled.\n" && exit 1; }

flavor=$(prop_get \
	"ro.vendor.build.flavor:{vendor,odm,vendor/odm}" \
	"ro.build.flavor:{vendor,odm,product,system,system/system}" \
	"ro.system.build.flavor:{system,system/system}" \
	"ro.build.type:{system,system/system}" \
)
release=$(prop_get \
	"ro.build.version.release:{system,system/system,vendor}" \
	"ro.vendor.build.version.release:vendor" \
	"ro.system.build.version.release:{system,system/system}" \
)
id=$(prop_get \
	"ro.build.id:{system,system/system,vendor}" \
	"ro.vendor.build.id:vendor" \
	"ro.system.build.id:{system,system/system}" \
)
tags=$(prop_get \
	"ro.build.tags:{system,system/system,vendor}" \
	"ro.vendor.build.tags:vendor" \
	"ro.system.build.tags:{system,system/system}" \
)
platform=$(prop_get \
	"ro.board.platform:{system,system/system,vendor}" \
	"ro.vendor.board.platform:vendor" \
	"ro.system.board.platform:{system,system/system}" \
)
manufacturer=$(prop_get \
	"ro.product.manufacturer:{system,system/system,vendor}" \
	"ro.product.brand.sub:system/system/euclid/my_product" \
	"ro.vendor.product.manufacturer:vendor" \
	"ro.product.vendor.manufacturer:vendor" \
	"ro.system.product.manufacturer:{system,system/system}" \
	"ro.product.system.manufacturer:{system,system/system}" \
	"ro.product.odm.manufacturer:vendor/odm" \
	"ro.product.manufacturer:{oppo_product,my_product,product}" \
	"ro.product.manufacturer:vendor/euclid/*" \
	"ro.system.product.manufacturer:vendor/euclid/*" \
	"ro.product.product.manufacturer:vendor/euclid/product" \
	"ro.product.vendor.manufacturer:vendor" \
	"ro.product.system.manufacturer:{system,system/system}" \
)
fingerprint=$(prop_get \
	"ro.build.fingerprint:{system,system/system}" \
	"ro.vendor.build.fingerprint:vendor" \
	"ro.system.build.fingerprint:{system,system/system}" \
	"ro.product.build.fingerprint:product" \
	"ro.build.fingerprint:{oppo_product,my_product}" \
	"ro.system.build.fingerprint:my_product" \
	"ro.vendor.build.fingerprint:my_product" \
	"ro.bootimage.build.fingerprint:vendor" \
)
brand=$(prop_get \
	"ro.product.brand:{system,system/system,vendor}" \
	"ro.product.brand.sub:system/system/euclid/my_product" \
	"ro.product.vendor.brand:vendor" \
	"ro.vendor.product.brand:vendor" \
	"ro.product.system.brand:{system,system/system}" \
)
# OPPO brand override: prefer euclid value if brand is empty or "OPPO"
[[ -z "${brand}" || "${brand}" == "OPPO" ]] && brand=$(prop_get "ro.product.system.brand:vendor/euclid/*")
[[ -z "${brand}" ]] && brand=$(prop_get \
	"ro.product.product.brand:vendor/euclid/product" \
	"ro.product.odm.brand:vendor/odm" \
	"ro.product.brand:{oppo_product,my_product}" \
	"ro.product.brand:vendor/euclid/*" \
)
[[ -z "${brand}" ]] && brand=$(echo "$fingerprint" | cut -d'/' -f1)
codename=$(prop_get \
	"ro.product.device:{vendor,system,system/system}" \
	"ro.vendor.product.device.oem:vendor/euclid/odm" \
	"ro.product.vendor.device:vendor" \
	"ro.vendor.product.device:vendor" \
	"ro.product.system.device:{system,system/system}" \
	"ro.product.system.device:vendor/euclid/*" \
	"ro.product.product.device:vendor/euclid/*" \
	"ro.product.product.model:vendor/euclid/*" \
	"ro.product.device:{oppo_product,my_product}" \
	"ro.product.product.device:oppo_product" \
	"ro.product.system.device:my_product" \
	"ro.product.vendor.device:my_product" \
)
[[ -z "${codename}" ]] && codename=$(echo "$fingerprint" | cut -d'/' -f3 | cut -d':' -f1)
[[ -z "${codename}" ]] && codename=$(grep -m1 -oP "(?<=^ro.build.fota.version=).*" -hs {system,system/system}/build*.prop | cut -d'-' -f1 | head -1)
[[ -z "${codename}" ]] && codename=$(prop_get "ro.build.product:{vendor,system,system/system}")
description=$(prop_get \
	"ro.vendor.build.description:{vendor,odm,vendor/odm}" \
	"ro.product.build.description:{product,vendor/euclid/product,system_ext}" \
	"ro.build.description:{vendor,odm,product,system,system/system}" \
	"ro.system.build.description:{system,system/system}" \
)
product_model=$(prop_get \
	"ro.product.model:tr_manifest" \
	"ro.product.model:{odm,vendor/odm}" \
	"ro.product.odm.model:{odm,vendor/odm}" \
	"ro.product.model:{product,vendor,system,system/system}" \
	"ro.product.vendor.model:vendor" \
	"ro.product.product.model:{product,vendor/euclid/product}" \
	"ro.product.system.model:{system,system/system}" \
)
twrp_brand=$(prop_get \
	"ro.product.brand:tr_manifest" \
	"ro.product.brand:{odm,vendor/odm,vendor,product,system,system/system}" \
	"ro.product.odm.brand:{odm,vendor/odm}" \
	"ro.product.vendor.brand:vendor" \
	"ro.product.product.brand:{product,tr_product}" \
	"ro.product.system_ext.brand:system_ext" \
	"ro.product.system.brand:{system,system/system}" \
)
[[ -z "${twrp_brand}" ]] && twrp_brand="${brand:-${manufacturer}}"
incremental=$(prop_get \
	"ro.build.version.incremental:{system,system/system,vendor}" \
	"ro.vendor.build.version.incremental:vendor" \
	"ro.system.build.version.incremental:{system,system/system}" \
	"ro.build.version.incremental:my_product" \
	"ro.system.build.version.incremental:my_product" \
	"ro.vendor.build.version.incremental:my_product" \
)
# For Realme devices with empty incremental & fingerprint,
[[ -z "${incremental}" && "${brand}" =~ "realme" ]] && incremental=$(grep -m1 -oP "(?<=^ro.build.version.ota=).*" -hs {vendor/euclid/product,oppo_product}/build.prop | rev | cut -d'_' -f'1-2' | rev)
[[ -z "${incremental}" && -n "${description}" ]] && incremental=$(echo "${description}" | cut -d' ' -f4)
[[ -z "${description}" && -n "${incremental}" ]] && description="${flavor} ${release} ${id} ${incremental} ${tags}"
[[ -z "${description}" && -z "${incremental}" ]] && description="${codename}"
abilist=$(prop_get \
	"ro.product.cpu.abilist:{system,system/system}" \
	"ro.vendor.product.cpu.abilist:vendor" \
)
locale=$(prop_get "ro.product.locale:{system,system/system}")
density=$(prop_get "ro.sf.lcd_density:{system,system/system}")
is_ab=$(prop_get "ro.build.ab_update:{system,system/system,vendor}")
[[ -z "${is_ab}" ]] && is_ab="false"
treble_support=$(prop_get "ro.treble.enabled:{system,system/system}")
[[ -z "${treble_support}" ]] && treble_support="false"
otaver=$(prop_get \
	"ro.build.version.ota:{my_manifest,vendor/euclid/product,oppo_product,system,system/system}" \
)
[[ -n "${otaver}" && -z "${fingerprint}" ]] && branch="${otaver// /-}"
[[ -z "${otaver}" ]] && otaver=$(prop_get "ro.build.fota.version:{system,system/system}")
[[ -z "${branch}" ]] && branch="${description// /-}"

# Vendor-specific overrides — these refine values from the initial pass above
prop_override platform \
	"ro.vendor.mediatek.platform:vendor" \
	"ro.board.platform:vendor"
odm_brand=$(grep -hoP "(?<=^ro.product.odm.brand=).*" {odm/etc/*/build.default.prop,vendor/odm/etc/build.prop,odm/etc/build.prop,my_manifest/build.prop} 2>/dev/null | tail -1)
[[ -n "${odm_brand}" ]] && manufacturer="${odm_brand}"
odm_model=$(grep -hoP "(?<=^ro.product.odm.model=).*" my_manifest/build.prop 2>/dev/null | tail -1 | tr ' ' '-')
if [[ -n "${odm_model}" ]]; then
	codename="${odm_model}"
else
	odm_device=$(grep -hoP "(?<=^ro.product.odm.device=).*" {odm/etc/*/build.default.prop,vendor/odm/etc/build.prop,odm/etc/build.prop,my_manifest/build.prop} 2>/dev/null | tail -1 | tr ' ' '-')
	[[ -n "${odm_device}" ]] && codename="${odm_device}"
fi
prop_override fingerprint \
	"ro.build.fingerprint:my_manifest" \
	"ro.build.fingerprint:tr_manifest" \
	"ro.tr_product.build.fingerprint:tr_product" \
	"ro.product.build.fingerprint:product"
[[ -z "$fingerprint" ]] && prop_override fingerprint "ro.tr_region.build.fingerprint:tr_region"
prop_override incremental \
	"ro.build.version.incremental:my_manifest" \
	"ro.build.version.incremental:tr_manifest" \
	"ro.tr_product.build.version.incremental:tr_product" \
	"ro.product.build.version.incremental:product"
[[ -z "$incremental" ]] && prop_override incremental "ro.tr_region.build.version.incremental:tr_region"
if [[ -n "${fingerprint}" ]]; then
	fp_incremental=$(echo "${fingerprint}" | cut -d':' -f2 | cut -d'/' -f3)
	[[ -n "${fp_incremental}" && "${fp_incremental}" != "${incremental}" ]] && incremental="${fp_incremental}"
fi
prop_override brand "ro.product.system_ext.brand:system_ext"
prop_override density "ro.sf.lcd_density:{vendor,system,system/system,odm}"
transname=$(prop_get "ro.product.product.tran.device.name.default:product")
osver=$(prop_get "ro.os.version.release:product")
xosver=$(prop_get \
	"ro.tranos.version:product" \
	"ro.tranos.version:tr_product" \
)
sec_patch=$(prop_get "ro.build.version.security_patch:{system,system/system}")
xosid=$(prop_get \
	"ro.build.display.id:tr_manifest" \
	"ro.build.display.id:tr_region" \
	"ro.build.display.id:tr_product" \
)

# Detect Transsion firmware so non-Transsion dumps never get Transsion-specific labels
is_transsion=false
if [[ "${manufacturer,,}" =~ (infinix|tecno|itel|transsion) ]] \
	|| [[ "${brand,,}" =~ (infinix|tecno|itel|transsion) ]] \
	|| [[ -n "${transname}" ]] \
	|| [[ -n "${xosver}" ]] \
	|| [[ -d tr_manifest || -d tr_region || -d tr_product ]]; then
	is_transsion=true
fi

if [[ -z "${xosid}" ]] && [[ "${is_transsion}" == "true" ]]; then
	xosid=$(prop_get "ro.build.display.id:product")
fi
[[ -n "$xosid" ]] && branch="${xosid// /-}"

if command -v apktool >/dev/null 2>&1; then
	for overlay in TranSettingsApkResOverlay ItelSettingsResOverlay; do
	  file="product/overlay/${overlay}/${overlay}.apk"
	  if [ -f "$file" ]; then
	    apktool d "$file"
	    tranchipset="$(grep -oP '(?<=<string name="cpu_rate_cores">).*(?=</string>)' -ar ${overlay}/res/values/strings.xml)"
	    rm -rf "${overlay}"
	    break
	  fi
	done

	for trfile in tr_product/overlay/com_transsion_overlaysuw/*.apk; do
	  [ -e "$trfile" ] || continue

	  outdir="decoded_overlay"
	  apktool d "$trfile" -o "$outdir" -f

	  transname="$(grep -oP '(?<=<item>DEFAULT/)[^<]+' "$outdir/res/values/arrays.xml")"

	  rm -rf "$outdir"
	  break
	done
else
	printf "apktool not found, skipping APK overlay decoding (optional).\n"
fi

# Fallback when apktool is unavailable: read array/multi_device_name directly
# from the overlay APK (aapt2 preferred, raw strings as last resort).
if [[ -z "${transname}" ]]; then
	for trfile in tr_product/overlay/com_transsion_overlaysuw/*.apk; do
		[[ -e "${trfile}" ]] || continue
		if [[ -n "${AAPT2}" ]]; then
			transname=$("${AAPT2}" dump resources "${trfile}" 2>/dev/null | grep -A1 "array/multi_device_name" | grep -oP 'DEFAULT/\K[^"]+' | head -1)
		fi
		if [[ -z "${transname}" ]]; then
			transname=$(strings -a "${trfile}" 2>/dev/null | grep -oP 'DEFAULT/\K[^"<]+' | head -1)
		fi
		[[ -n "${transname}" ]] && break
	done
fi
[ -z "${tranchipset}" ] && tranchipset=$(cat tr_product/etc/asset/transettings/cpu_info 2>/dev/null)

if [ -z "${transname}" ] && [ -f "odm/etc/goldwatermark/configs/TranssionWM.json" ]; then
    transname="$(grep -oP '(?<=TEXT_BRAND_NAME": ")[^"]*' odm/etc/goldwatermark/configs/TranssionWM.json | head -n1 | xargs)"
fi

if [ -z "${transname}" ] && [ -f "odm/etc/asset/camera/goldwatermark/configs/TranssionWM.json" ]; then
    transname="${manufacturer} $(grep -oP '(?<=TEXT_BRAND_NAME": ")[^"]*' odm/etc/asset/camera/goldwatermark/configs/TranssionWM.json | head -n1 | xargs)"
fi

xiaominame=$(find {odm,vendor/odm}/etc/ {odm,vendor/odm}/ -maxdepth 2 -type f -name "build*.prop" 2>/dev/null | xargs -r grep -oP "(?<=^ro.product.odm.marketname=).*" 2>/dev/null | grep -v '^[a-z]*$' | sort -u | paste -sd '|' | sed 's/|/ | /g')

[ ! -n "${xiaominame}" ] && motoname=$(grep -hs "^ro\.product\..*\.model=" */etc/build.prop system/system/build.prop product/etc/motorola/props/*.prop | cut -d= -f2 | tr -d '\r' | awk '{$1=$1};1' | grep -i "moto" | sort -u | paste -sd "|" - | sed 's/|/ | /g')

opname=$(grep -hs -oP "(?<=^ro.vendor.oplus.market.name=).*" my_manifest/build.prop my_manifest/etc/build.prop 2>/dev/null | grep -v "^${codename}$" | tail -1)
[[ -z "${opname}" ]] && opname=$(grep -hs -oP "(?<=^ro.vendor.oplus.market.name=).*" {my_manifest,odm,vendor/odm,my_product,vendor}/build*.prop {my_manifest,odm,vendor/odm,my_product,vendor}/etc/build*.prop 2>/dev/null | grep -v "^${codename}$" | tail -1)
[[ -z "${opname}" ]] && opname=$(grep -hs -oP "(?<=^ro.vendor.oplus.market.name=).*" my_manifest/build.prop my_manifest/etc/build.prop 2>/dev/null | tail -1)

# If description is empty or generic (e.g. MediaTek MSSI/QSSI/GSI), synthesize a device-specific description
if [[ -z "${description}" || "${description}" =~ (mssi|qssi|gsi|^aosp_|^sys_) ]]; then
	device_title="${transname:-${opname:-${xiaominame:-${motoname:-${brand:-${manufacturer}} ${codename}}}}}"
	device_title="$(echo "${device_title}" | xargs)"
	if [[ -n "${device_title}" ]]; then
		description="${device_title} ${release} ${id} ${incremental} ${tags}"
		description="$(echo "${description}" | xargs)"
	fi
fi
[[ -z "${branch}" || "${branch}" =~ (mssi|qssi|gsi|^aosp_|^sys_) ]] && branch="${description// /-}"
[[ -n "$xosid" ]] && branch="${xosid// /-}"

CPU_MODEL=$(prop_get "ro.product.oplus.cpuinfo:my_product")
opchipset=$(grep "model_name=\"$CPU_MODEL\"" my_stock/etc/extension/config_processor_com.android.settings.xml 2>/dev/null | grep -Po '(?<=name_en=")[^"]*')

repo=$(printf "${manufacturer}" && echo -e "/${codename}")

kernel_version=$(strings boot/kernel 2>/dev/null | grep -m1 -oP 'Linux version \K[\d.]+-[\w-]+')
[ -z "$kernel_version" ] && kernel_version=$(strings boot/kernel 2>/dev/null | grep -oP '\b[0-9]+\.[0-9]+\.[0-9]+-[\w.-]+' | tail -n1)
[ -z "$kernel_version" ] && kernel_version=$(zcat boot/kernel 2>/dev/null | strings | grep -i Android | grep -oP '\b[0-9]+\.[0-9]+\.[0-9]+-[\w.-]+' | tail -n1)

date=$(prop_get \
	"ro.build.date:tr_manifest" \
	"ro.vendor.build.date:my_manifest" \
	"ro.bootimage.build.date:my_manifest" \
	"ro.build.date:{system,system/system,product}" \
	"ro.vendor.build.date:vendor" \
	"ro.system.build.date:{system,system/system}" \
)
first_api_level=$(find {tr_product,vendor,odm,vendor/odm,product,my_manifest,system,system/system} -maxdepth 2 -type f -name "build*.prop" 2>/dev/null | xargs -r grep -h -oP "(?<=^ro\.product\.first_api_level=).*" 2>/dev/null | grep -v "^10000$" | tail -1)
if [[ -z "${first_api_level}" ]]; then
	first_api_level=$(prop_get \
		"ro.board.first_api_level:{vendor,odm,vendor/odm}" \
		"ro.board.api_level:{vendor,odm,vendor/odm}" \
		"ro.product.first_api_level:{vendor,odm,vendor/odm,product,my_manifest,system,system/system}" \
	)
	[[ "${first_api_level}" == "10000" ]] && first_api_level=""
fi

region=$(prop_get \
	"ro.oplus.image.my_region.type:{my_region,my_manifest}" \
	"ro.miui.region:{odm,vendor/odm,product,system}" \
	"ro.csc.country_code:product" \
	"ro.tr_region.name:{tr_region,tr_manifest,tr_product,product}" \
	"ro.product.tran.region:{tr_region,tr_manifest,tr_product,product}" \
	"ro.tran_region.name:{tr_region,tr_manifest,tr_product,product}" \
	"ro.product.brand.sub:{tr_region,tr_manifest,system/system/euclid/my_product}" \
)
if [[ -z "${region}" ]]; then
	if [[ "${fingerprint}" =~ /([A-Za-z0-9_]+)-([A-Z]{2,5})/ ]]; then
		region="${BASH_REMATCH[2]}"
	elif [[ "${xosid}" =~ \(([A-Z]{2})[0-9] ]]; then
		region="${BASH_REMATCH[1]}"
	fi
fi

display_id=$(prop_get \
	"ro.build.display.id.show:my_manifest" \
	"ro.build.display.id:{my_manifest,system,system/system,product,vendor}" \
)
clean_display_id="${display_id}"
clean_display_id="${clean_display_id% release-keys}"
clean_display_id="${clean_display_id% test-keys}"
[[ -n "${tags}" ]] && clean_display_id="${clean_display_id% ${tags}}"

oplus_ver=$(prop_get \
	"ro.build.version.oplusrom.display:{my_manifest,my_product,system_ext}" \
	"ro.build.version.oplusrom:{my_manifest,my_product,system_ext}" \
)
miui_ver=$(prop_get \
	"ro.mi.os.version.incremental:{odm,vendor/odm,product,system}" \
	"ro.miui.ui.version.name:{odm,vendor/odm,product,system}" \
)
oneui_ver=$(prop_get \
	"ro.build.version.oneui:{product,system}" \
	"ro.build.version.sep:{product,system}" \
)
vivo_ver=$(prop_get \
	"ro.vivo.os.build.display.id:{product,system}" \
	"ro.vivo.os.version:{product,system}" \
)

tran_os_name=""
if [[ "${is_transsion}" == "true" ]]; then
	tranos_type=$(prop_get "ro.tranos.type:{tr_product,tr_manifest,product}")
	case "${tranos_type,,}" in
		xos)   tran_os_name="XOS" ;;
		hios)  tran_os_name="HiOS" ;;
		itelos) tran_os_name="itelOS" ;;
	esac
	if [[ -z "${tran_os_name}" ]]; then
		# Brand properties may include suffixes, e.g. "INFINIX MOBILITY LIMITED" or "TECNO MOBILE LIMITED"
		case "${manufacturer,,} ${brand,,} ${transname,,}" in
			*infinix*) tran_os_name="XOS" ;;
			*tecno*)   tran_os_name="HiOS" ;;
			*itel*)    tran_os_name="itelOS" ;;
			*)         tran_os_name="TranOS" ;;
		esac
	fi
fi
tran_os_ver="${xosver}"
if [[ "${tran_os_ver,,}" =~ ^(xos|hios|itelos|tranos)[._-]?(.*)$ ]]; then
	tran_os_ver="${BASH_REMATCH[2]}"
fi
tran_os_ver="$(printf '%s' "${tran_os_ver}" | xargs)"

platform_display="${platform}"
if [ -n "${tranchipset}" ]; then
	platform_display="${platform} (${tranchipset})"
elif [ -n "${opchipset}" ]; then
	platform_display="${platform} (${opchipset})"
fi

# OPLUS project ID & matched DTBO(s) (used for camera, display, and battery extraction)
oplus_prj=$(prop_get \
	"ro.separate.soft:{odm,vendor/odm,my_product,my_manifest,vendor}" \
	"ro.boot.prjname:{odm,vendor/odm,my_product,my_manifest,vendor}" \
)
matched_dtbos=()
if [[ -n "${oplus_prj}" ]] && command -v python3 >/dev/null 2>&1; then
	while IFS= read -r _dtbo; do
		[[ -n "${_dtbo}" ]] && matched_dtbos+=("${_dtbo}")
	done < <(OPLUS_PRJ="${oplus_prj}" python3 - <<'PY' 2>/dev/null
import glob, os, re
raw = os.environ.get("OPLUS_PRJ", "").strip()
try:
    prj_int = int(raw, 0)
except ValueError:
    raise SystemExit(0)
prj_hex = f"0x{prj_int:x}"
prj_dec = str(prj_int)
pat = re.compile(
    rf"\b(?:support-dtsino|match-projects|oplus,dtsi_no|oplus,project-id)\s*=\s*<[^>]*\b(?:{re.escape(prj_hex)}|{re.escape(prj_dec)})\b[^>]*>",
    re.I,
)
for dts in sorted(glob.glob("dtbodts/*.dts")):
    try:
        txt = open(dts, "r", errors="ignore").read()
    except Exception:
        continue
    if pat.search(txt):
        print(dts)
PY
	)
fi

# Camera & Charging Extraction
rearcam_display=""
frontcam_display=""
charging=""
if [[ "${is_transsion}" == "true" ]]; then
	rearcam=$(prop_get \
		"ro.tr_build.rearcamera.config:{tr_product,tr_manifest,product,vendor,odm}" \
	)
	frontcam=$(prop_get \
		"ro.tr_build.frontcamera.config:{tr_product,tr_manifest,product,vendor,odm}" \
	)
	charging_power=$(prop_get \
		"ro.tr_charging.animation_wire_power:{tr_product,tr_manifest,product,vendor,odm}" \
	)
	[[ -n "${charging_power}" && "${charging_power}" =~ ^[0-9]+$ ]] && charging="${charging_power}W"

	# Camera Sensors Resolution
	rear_sensor_list=()
	if [[ -f "odm/etc/vconfig/camera/tran_camera_stereo_setting.json" ]]; then
		while IFS= read -r s; do
			s_clean=$(echo "$s" | sed -e "s/_MIPI_RAW//I" -e "s/_RAW//I" -e "s/WIDE//I" | tr "[:lower:]" "[:upper:]")
			[[ -n "$s_clean" ]] && rear_sensor_list+=("$s_clean")
		done < <(jq -r '.Sensors[].Name' odm/etc/vconfig/camera/tran_camera_stereo_setting.json 2>/dev/null)
	fi
	if [[ ${#rear_sensor_list[@]} -eq 0 ]]; then
		s0=$(grep -A 25 "sensor0" dtbodts/*.dts vendor_bootdts/*.dts 2>/dev/null | grep -oP "(?<=sensor-names = \")[^\",]+" | sed "s/_mipi_raw//I; s/_raw//I" | tr "[:lower:]" "[:upper:]" | tail -1)
		s2=$(grep -A 25 "sensor2" dtbodts/*.dts vendor_bootdts/*.dts 2>/dev/null | grep -oP "(?<=sensor-names = \")[^\",]+" | sed "s/_mipi_raw//I; s/_raw//I; s/WIDE//I" | tr "[:lower:]" "[:upper:]" | head -1)
		[[ -n "$s0" ]] && rear_sensor_list+=("$s0")
		[[ -n "$s2" ]] && rear_sensor_list+=("$s2")
	fi
	# Newer Transsion DTBOs list the primary rear sensor as the first
	# cam0_enable_sensor entry. Keep the older sources above; use this only
	# as a fallback and ignore the alternate module.
	if [[ ${#rear_sensor_list[@]} -eq 0 ]]; then
		s_cam0=$(grep -hoP 'cam0_enable_sensor\s*=\s*"\K[^" ]+' dtbodts/*.dts vendor_bootdts/*.dts 2>/dev/null | head -1 | sed -E 's/_mipi_raw$//I; s/_raw$//I; s/(st|ts|txd)$//I' | tr "[:lower:]" "[:upper:]")
		[[ -n "$s_cam0" ]] && rear_sensor_list+=("$s_cam0")
	fi

	front_sensor=""
	front_sensor=$(grep -A 25 "sensor1" dtbodts/*.dts vendor_bootdts/*.dts 2>/dev/null | grep -oP "(?<=sensor-names = \")[^\",]+" | sed "s/_mipi_raw//I; s/_raw//I" | tr "[:lower:]" "[:upper:]" | head -1)
	if [[ -z "${front_sensor}" ]]; then
		front_sensor=$(ls odm/lib64/libCamera_*front* 2>/dev/null | grep -oP "libCamera_\K[a-zA-Z0-9]+" | sed "s/front.*//I" | tr "[:lower:]" "[:upper:]" | head -1)
	fi
	# Fallback for newer DTBOs: first cam1_enable_sensor entry (non-alternate).
	if [[ -z "${front_sensor}" ]]; then
		front_sensor=$(grep -hoP 'cam1_enable_sensor\s*=\s*"\K[^" ]+' dtbodts/*.dts vendor_bootdts/*.dts 2>/dev/null | head -1 | sed -E 's/_mipi_raw$//I; s/_raw$//I; s/(st|ts|txd)$//I' | tr "[:lower:]" "[:upper:]")
	fi

	rear_sensor_str=""
	if [[ ${#rear_sensor_list[@]} -gt 0 ]]; then
		rear_sensor_str=$(printf '%s, ' "${rear_sensor_list[@]}")
		rear_sensor_str="${rear_sensor_str%, }"
	fi

	rearcam_display="${rearcam}"
	if [[ -n "${rearcam}" && -n "${rear_sensor_str}" ]]; then
		rearcam_display="${rearcam} (${rear_sensor_str})"
	elif [[ -z "${rearcam}" && -n "${rear_sensor_str}" ]]; then
		rearcam_display="${rear_sensor_str}"
	fi

	frontcam_display="${frontcam}"
	if [[ -n "${frontcam}" && -n "${front_sensor}" ]]; then
		frontcam_display="${frontcam} (${front_sensor})"
	elif [[ -z "${frontcam}" && -n "${front_sensor}" ]]; then
		frontcam_display="${front_sensor}"
	fi
else
	rearcam=$(prop_get \
		"ro.vendor.oplus.camera.backCamSize:{odm,vendor/odm,my_product,my_manifest,vendor}" \
	)
	frontcam=$(prop_get \
		"ro.vendor.oplus.camera.frontCamSize:{odm,vendor/odm,my_product,my_manifest,vendor}" \
	)
	rear_sensor_str=""
	front_sensor=""
	if command -v python3 >/dev/null 2>&1; then
		cam_dts_list=""
		if [[ ${#matched_dtbos[@]} -gt 0 ]]; then
			cam_dts_list=$(printf '%s\n' "${matched_dtbos[@]}")
		fi
		while IFS='=' read -r _ck _cv; do
			case "${_ck}" in
				REAR)     rear_sensor_str="${_cv}" ;;
				FRONT)    front_sensor="${_cv}" ;;
				CHARGING) charging="${_cv}" ;;
			esac
		done < <(CAM_DTS="${cam_dts_list}" OPLUS_PRJ="${oplus_prj}" python3 - <<'PY' 2>/dev/null
import glob, os, re

matched = [p for p in os.environ.get("CAM_DTS", "").splitlines() if p]
dtbos = sorted(glob.glob("dtbodts/*.dts"))
if matched:
    files = matched
elif os.environ.get("OPLUS_PRJ", "").strip() and len(dtbos) > 1:
    files = []
else:
    files = dtbos + sorted(glob.glob("vendor_bootdts/*.dts"))

# Only include recognizable camera sensor IC model names; skip OEM-obfuscated codenames (e.g. DIGIBABYC2MAIN)
REAL_SENSOR_RE = re.compile(
    r"^(?:IMX|LYT|S5K|OV|GC|HI|SC|BF|SP|AR|SR|MN|JN|HP|HM|GN|GM|GW|GD|GH)[0-9][A-Z0-9_]*$",
    re.I,
)

def clean_sensor(name):
    name = re.sub(r"_mipi_raw$", "", name, flags=re.I)
    name = re.sub(r"_raw$", "", name, flags=re.I)
    name = name.strip().upper()
    return name if REAL_SENSOR_RE.match(name) else ""

def extract_sensor_blocks(txt):
    res = []
    for m in re.finditer(r"\bsensor(\d+)(?:@[0-9a-fA-F]+)?\s*\{", txt):
        idx = int(m.group(1))
        depth = 0
        start = m.end() - 1
        for i in range(start, len(txt)):
            c = txt[i]
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    res.append((idx, txt[start:i + 1]))
                    break
    return res

rear_by_idx = {}
front_by_idx = {}
wired_w = None
for path in files:
    try:
        txt = open(path, "r", errors="ignore").read()
    except Exception:
        continue
    for idx, blk in extract_sensor_blocks(txt):
        if re.search(r'\bstatus\s*=\s*"disabled"', blk):
            continue
        nm = re.search(r'\bsensor-names\s*=\s*"([^"]+)"', blk)
        if not nm:
            continue
        raw_name = nm.group(1).split(",")[0].split()[0]
        first_name = clean_sensor(raw_name)
        if not first_name:
            continue
        is_front = (idx == 1) or bool(re.search(r"FRONT", raw_name, re.I))
        target = front_by_idx if is_front else rear_by_idx
        target.setdefault(idx, first_name)
    # OPLUS wired fast-charging wattage (track,wired_max_power in mW; last overlay entry wins)
    pw_vals = [int(x, 0) for x in re.findall(r"\btrack,wired_max_power\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", txt)]
    if pw_vals:
        raw_pw = pw_vals[-1]
        watts = int(round(raw_pw / 1000.0)) if raw_pw >= 1000 else raw_pw
        if 10 <= watts <= 300:
            wired_w = watts

rear_order = [0, 2, 4, 3, 5]
rear_list = []
for idx in rear_order + sorted(k for k in rear_by_idx if k not in rear_order):
    if idx in rear_by_idx and rear_by_idx[idx] not in rear_list:
        rear_list.append(rear_by_idx[idx])

front_list = []
for idx in sorted(front_by_idx):
    if front_by_idx[idx] not in front_list:
        front_list.append(front_by_idx[idx])

if rear_list:
    print("REAR=" + ", ".join(rear_list))
if front_list:
    print("FRONT=" + ", ".join(front_list))
if wired_w:
    print(f"CHARGING={wired_w}W")
PY
		)
	fi

	rearcam_display="${rearcam}"
	if [[ -n "${rearcam}" && -n "${rear_sensor_str}" ]]; then
		rearcam_display="${rearcam} (${rear_sensor_str})"
	elif [[ -z "${rearcam}" && -n "${rear_sensor_str}" ]]; then
		rearcam_display="${rear_sensor_str}"
	fi

	frontcam_display="${frontcam}"
	if [[ -n "${frontcam}" && -n "${front_sensor}" ]]; then
		frontcam_display="${frontcam} (${front_sensor})"
	elif [[ -z "${frontcam}" && -n "${front_sensor}" ]]; then
		frontcam_display="${front_sensor}"
	fi
fi

# Display Information Extraction
disp_type=""
is_optical_fp=$(prop_get \
	"ro.tr_fingerprint.optical.feature.support:{tr_product,tr_manifest,product,vendor,odm}" \
	"ro.hardware.fingerprint.optical:{vendor,odm,system}" \
	"vendor.fingerprint.optical:{vendor,odm}" \
)
# Optical under-display FP is a physical guarantee of an AMOLED panel.
# Also check for explicit AMOLED/OLED driver ICs or compatible strings.
if [[ "${is_optical_fp}" == "1" || "${is_optical_fp}" == "true" ]] \
	|| grep -qiE "(vtdr|rm69|ea80|sw434|s6e|nt377|nt378|amoled|oled)" dtbodts/*.dts vendor_bootdts/*.dts bootdts/*.dts 2>/dev/null; then
	disp_type="AMOLED"
elif grep -qP 'compatible\s*=\s*"[^"]*\bips\b' dtbodts/*.dts vendor_bootdts/*.dts bootdts/*.dts 2>/dev/null; then
	disp_type="IPS LCD"
fi

disp_res=""
lcm_w=$(prop_get \
	"ro.vendor.camera.lcm.width:{odm,vendor/odm,vendor}" \
	"ro.display.width:{vendor,system,system/system,product,odm}" \
	"ro.vendor.display.width:{vendor,odm}" \
	"ro.sf.lcd_width:{vendor,system,system/system,odm}" \
)
lcm_h=$(prop_get \
	"ro.vendor.camera.lcm.height:{odm,vendor/odm,vendor}" \
	"ro.display.height:{vendor,system,system/system,product,odm}" \
	"ro.vendor.display.height:{vendor,odm}" \
	"ro.sf.lcd_height:{vendor,system,system/system,odm}" \
)
if [[ -n "${lcm_w}" && -n "${lcm_h}" ]]; then
	disp_res="${lcm_w}x${lcm_h}"
elif command -v python3 >/dev/null 2>&1; then
	res_dts_list=""
	if [[ ${#matched_dtbos[@]} -gt 0 ]]; then
		res_dts_list=$(printf '%s\n' "${matched_dtbos[@]}")
	fi
	disp_res=$(RES_DTS="${res_dts_list}" OPLUS_PRJ="${oplus_prj}" python3 - <<'PY' 2>/dev/null
import glob, os, re

matched = [p for p in os.environ.get("RES_DTS", "").splitlines() if p]
dtbos = sorted(glob.glob("dtbodts/*.dts"))
if matched:
    files = matched
elif os.environ.get("OPLUS_PRJ", "").strip() and len(dtbos) > 1:
    files = []
else:
    files = dtbos + sorted(glob.glob("vendor_bootdts/*.dts")) + sorted(glob.glob("bootdts/*.dts"))

pairs = (
    (r"\bpic_width\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", r"\bpic_height\s*=\s*<(0x[0-9a-fA-F]+|\d+)>"),
    (r"\bqcom,mdss-dsi-panel-width\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", r"\bqcom,mdss-dsi-panel-height\s*=\s*<(0x[0-9a-fA-F]+|\d+)>"),
    (r"\bhactive\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", r"\bvactive\s*=\s*<(0x[0-9a-fA-F]+|\d+)>"),
)

for path in files:
    try:
        txt = open(path, "r", errors="ignore").read()
    except Exception:
        continue
    for wp, hp in pairs:
        ws = [int(x, 0) for x in re.findall(wp, txt) if 480 <= int(x, 0) <= 4096]
        hs = [int(x, 0) for x in re.findall(hp, txt) if 800 <= int(x, 0) <= 5000]
        if ws and hs:
            print(f"{ws[0]}x{hs[0]}")
            raise SystemExit(0)
PY
	)
fi

disp_hz=""
# Prefer OPLUS device-specific refresh_rate_config.xml over multi-board/multi-panel DTS
if [[ -f "my_product/etc/refresh_rate_config.xml" ]] && command -v python3 >/dev/null 2>&1; then
	disp_hz=$(python3 - <<'PY' 2>/dev/null
import re
try:
    txt = open("my_product/etc/refresh_rate_config.xml", "r", errors="ignore").read()
except Exception:
    raise SystemExit(0)
rate_map = {1: 90, 2: 60, 3: 120, 4: 144, 5: 165}
for m in re.finditer(r"\b(\d+)\s*\(\s*(60|90|120|144|165)\s*hz\s*\)", txt[:2000], re.I):
    rate_map[int(m.group(1))] = int(m.group(2))
cm = re.search(r'<config\b[^>]*\bmaxrefreshsettings\s*=\s*"(\d+)"', txt, re.I)
if cm:
    val = int(cm.group(1))
    hz = val if val in (60, 90, 120, 144, 165) else rate_map.get(val)
    if hz:
        print(f"{hz}Hz")
PY
	)
fi
if [[ -z "${disp_hz}" ]]; then
	if [[ ${#matched_dtbos[@]} -gt 0 ]]; then
		max_hz=$(grep -hoPi "\b(60|90|120|144|165)(?=hz\b)" "${matched_dtbos[@]}" 2>/dev/null | sort -nu | tail -1)
	else
		max_hz=$(grep -hoPi "\b(60|90|120|144|165)(?=hz\b)" dtbodts/*.dts vendor_bootdts/*.dts bootdts/*.dts 2>/dev/null | sort -nu | tail -1)
	fi
	[[ -n "${max_hz}" ]] && disp_hz="${max_hz}Hz"
fi

display_info=""
disp_parts=()
[[ -n "${disp_type}" ]] && disp_parts+=("${disp_type}")
[[ -n "${disp_res}" ]] && disp_parts+=("${disp_res}")
if [[ -n "${disp_hz}" && -n "${density}" && "${density}" != "undefined" ]]; then
	disp_parts+=("${disp_hz} (${density} dpi)")
elif [[ -n "${disp_hz}" ]]; then
	disp_parts+=("${disp_hz}")
elif [[ -n "${density}" && "${density}" != "undefined" ]]; then
	disp_parts+=("${density} dpi")
fi
if [[ ${#disp_parts[@]} -gt 0 ]]; then
	display_info=$(printf '%s, ' "${disp_parts[@]}")
	display_info="${display_info%, }"
fi

# Battery Capacity Extraction (bat0 primary: MPC8011/8012 FW -> OPLUS power_profile/DTBO -> active mtk_gauge -> QCOM/Linux DTS -> overlay power_profile.xml)
battery_cap=""
if command -v python3 >/dev/null 2>&1; then
	battery_cap=$(OPLUS_PRJ="${oplus_prj}" python3 - <<'PY' 2>/dev/null
import glob, os, re, struct, zipfile

def valid_cap(val):
    return 2000 <= val <= 25000

def valid_volt(v):
    return (3400 <= v <= 4200) or (7000 <= v <= 8400)

# 1. External MPC8011/MPC8012 fuel gauge firmware (bat0 primary)
mpc_candidates = [
    ("odm/firmware/bat0_fw_master_mpc8011.bin", 0xc072),
    ("vendor/firmware/bat0_fw_master_mpc8011.bin", 0xc072),
    ("odm/firmware/bat0_fw_master_mpc8012.bin", 0x1b072),
    ("vendor/firmware/bat0_fw_master_mpc8012.bin", 0x1b072),
]
for path, off in mpc_candidates:
    if os.path.isfile(path) and os.path.getsize(path) >= off + 4:
        try:
            with open(path, "rb") as f:
                f.seek(off)
                cap, volt = struct.unpack("<HH", f.read(4))
            if valid_cap(cap) and valid_volt(volt):
                print(f"{cap} mAh")
                raise SystemExit(0)
        except Exception:
            pass

dts_files = []
for pat in ("dtbodts/*.dts", "vendor_bootdts/*.dts", "bootdts/*.dts"):
    dts_files.extend(sorted(glob.glob(pat)))

# 2. OPLUS device-specific sources (must precede base SoC mtk_gauge in vendor_bootdts)
for xml_path in (
    "my_product/etc/power_profile/power_profile.xml",
    "odm/etc/power_profile/power_profile.xml",
):
    if os.path.isfile(xml_path):
        try:
            xml_txt = open(xml_path, "r", errors="ignore").read()
            m = re.search(r'<item\s+name\s*=\s*"battery\.capacity"\s*>\s*([0-9]+(?:\.[0-9]+)?)\s*</item>', xml_txt)
            if m:
                cap = int(round(float(m.group(1))))
                if valid_cap(cap):
                    print(f"{cap} mAh")
                    raise SystemExit(0)
        except Exception:
            pass

oplus_prj_raw = os.environ.get("OPLUS_PRJ", "").strip()
oplus_prj_int = None
if oplus_prj_raw:
    try:
        oplus_prj_int = int(oplus_prj_raw, 0)
    except ValueError:
        oplus_prj_int = None

dtbo_files = sorted(glob.glob("dtbodts/*.dts"))
oplus_dtbo_candidates = []
if oplus_prj_int is not None:
    prj_hex = f"0x{oplus_prj_int:x}"
    prj_dec = str(oplus_prj_int)
    prj_pat = re.compile(
        rf"\b(?:support-dtsino|match-projects|oplus,dtsi_no|oplus,project-id)\s*=\s*<[^>]*\b(?:{re.escape(prj_hex)}|{re.escape(prj_dec)})\b[^>]*>",
        re.I,
    )
    for dts in dtbo_files:
        try:
            txt = open(dts, "r", errors="ignore").read()
        except Exception:
            continue
        if prj_pat.search(txt):
            oplus_dtbo_candidates.append((dts, txt))
elif len(dtbo_files) == 1:
    try:
        oplus_dtbo_candidates.append((dtbo_files[0], open(dtbo_files[0], "r", errors="ignore").read()))
    except Exception:
        pass

for _, txt in oplus_dtbo_candidates:
    for m in re.finditer(r"\boplus,batt_capacity_mah\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", txt):
        cap = int(m.group(1), 0)
        if valid_cap(cap):
            print(f"{cap} mAh")
            raise SystemExit(0)

def extract_blocks(txt, node_pat):
    blocks = []
    for m in re.finditer(node_pat + r"\s*\{", txt):
        depth = 0
        start = m.end() - 1
        for i in range(start, len(txt)):
            c = txt[i]
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    blocks.append(txt[start:i + 1])
                    break
    return blocks

# 3. Active MediaTek PMIC mtk_gauge / mtk-gauge (prefer tran_Q_diff nominal for bat0, fallback battery0_profile t1=25C / t0=50C)
for dts in dts_files:
    try:
        txt = open(dts, "r", errors="ignore").read()
    except Exception:
        continue
    for blk in extract_blocks(txt, r"\bmtk[_-]gauge\b"):
        if re.search(r'\bstatus\s*=\s*"disabled"', blk):
            continue
        qm = re.search(r"\btran[_-]Q[_-]diff\s*=\s*<([^>]+)>;", blk, re.I)
        if qm:
            qvals = [int(x, 0) for x in qm.group(1).split()]
            if qvals and valid_cap(qvals[0]):
                print(f"{qvals[0]} mAh")
                raise SystemExit(0)
        um = re.search(r"\b(?:UNIT_MULTIPLE|unit-multiple)\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", blk)
        unit_mult = int(um.group(1), 0) if um else 1
        if unit_mult <= 0:
            unit_mult = 1
        for prof_name in ("battery0_profile_t1", "battery0-profile-t1", "battery0_profile_t0", "battery0-profile-t0"):
            pm = re.search(rf"\b{re.escape(prof_name)}\s*=\s*<([^>]+)>;", blk)
            if not pm:
                continue
            vals = [int(x, 0) for x in pm.group(1).split()]
            cm = re.search(rf"\b{re.escape(prof_name)}[_-]col\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", blk)
            col = int(cm.group(1), 0) if cm else 4
            if col <= 0 or len(vals) < col:
                continue
            raw_mah = vals[-col]
            cap = int(round(raw_mah * unit_mult / 10.0))
            if valid_cap(cap):
                print(f"{cap} mAh")
                raise SystemExit(0)

# 4. Qualcomm / generic Linux DTS battery properties
for dts in dts_files:
    try:
        txt = open(dts, "r", errors="ignore").read()
    except Exception:
        continue
    for prop, div in (
        (r"qcom,fcc-mah", 1),
        (r"qcom,nom-batt-capacity-mah", 1),
        (r"charge-full-design-microamp-hours", 1000),
    ):
        for m in re.finditer(rf"\b{prop}\s*=\s*<(0x[0-9a-fA-F]+|\d+)>", txt):
            cap = int(round(int(m.group(1), 0) / div))
            if valid_cap(cap):
                print(f"{cap} mAh")
                raise SystemExit(0)

# 5. Fallback: power_profile.xml from overlay APKs or framework-res.apk
def parse_power_profile_cap(data):
    if len(data) < 8:
        return None
    pos = 8
    strings = []
    show_next = False
    while pos + 8 <= len(data):
        ctype, hsize, csize = struct.unpack_from("<HHI", data, pos)
        if csize < 8 or pos + csize > len(data):
            break
        if ctype == 0x0001 and pos + 28 <= len(data):
            scount, stcount, flags, soff, st_off = struct.unpack_from("<IIIII", data, pos + 8)
            is_utf8 = (flags & 0x100) != 0
            offsets = struct.unpack_from(f"<{scount}I", data, pos + 28)
            base = pos + soff
            for o in offsets:
                p = base + o
                if is_utf8:
                    l1 = data[p]; p += 1
                    if l1 & 0x80: p += 1
                    l2 = data[p]; p += 1
                    if l2 & 0x80: l2 = ((l2 & 0x7f) << 8) | data[p]; p += 1
                    strings.append(data[p:p + l2].decode("utf-8", "replace"))
                else:
                    l = struct.unpack_from("<H", data, p)[0]; p += 2
                    if l & 0x8000: l = ((l & 0x7fff) << 16) | struct.unpack_from("<H", data, p)[0]; p += 2
                    strings.append(data[p:p + l * 2].decode("utf-16le", "replace"))
        elif ctype == 0x0102 and pos + 36 <= len(data):
            ns, name, attr_start, attr_size, attr_cnt = struct.unpack_from("<IIHHH", data, pos + 16)
            show_next = False
            ap = pos + 16 + attr_start
            for _ in range(attr_cnt):
                if ap + 20 > pos + csize:
                    break
                ans, aname, araw, asz, az, atype, adata = struct.unpack_from("<IIIHBBI", data, ap)
                k = strings[aname] if aname < len(strings) else ""
                v = strings[araw] if araw != 0xffffffff and araw < len(strings) else ""
                if k == "name" and v == "battery.capacity":
                    show_next = True
                ap += attr_size
        elif ctype == 0x0104 and show_next and pos + 20 <= len(data):
            txt_idx = struct.unpack_from("<I", data, pos + 16)[0]
            if txt_idx < len(strings):
                try:
                    val = int(round(float(strings[txt_idx].strip())))
                    if valid_cap(val):
                        return val
                except Exception:
                    pass
            show_next = False
        pos += csize
    return None

apk_candidates = []
for pat in (
    "odm/overlay/**/*Framework*Overlay*.apk",
    "vendor/overlay/**/*Framework*Overlay*.apk",
    "product/overlay/**/*Framework*Overlay*.apk",
    "tr_product/overlay/**/*overlay*.apk",
    "system/system/framework/framework-res.apk",
    "system/framework/framework-res.apk",
):
    apk_candidates.extend(sorted(glob.glob(pat, recursive=True)))

for apk in apk_candidates:
    try:
        with zipfile.ZipFile(apk) as z:
            if "res/xml/power_profile.xml" in z.namelist():
                cap = parse_power_profile_cap(z.read("res/xml/power_profile.xml"))
                if cap:
                    print(f"{cap} mAh")
                    raise SystemExit(0)
    except Exception:
        pass
PY
	)
fi

battery_display=""
if [[ -n "${battery_cap}" && -n "${charging}" ]]; then
	battery_display="${battery_cap}, ${charging}"
elif [[ -n "${battery_cap}" ]]; then
	battery_display="${battery_cap}"
fi

# Repo README File
cat <<EOF > "${OUTDIR}"/README.md
## FIRMWARE DUMP
### ${description}
EOF

outfile="${OUTDIR}/README.md"

[ -n "${manufacturer}" ]   && echo "- Brand: ${manufacturer}" >> "$outfile"
[ -n "${codename}" ]       && echo "- Model: ${codename}" >> "$outfile"
[ -n "${transname}" ]      && echo "- Transsion name: ${transname}" >> "$outfile"
[ -n "${xiaominame}" ]      && echo "- Xiaomi name: ${xiaominame}" >> "$outfile"
[ -n "${motoname}" ]      && echo "- Moto name: ${motoname}" >> "$outfile"
[ -n "${opname}" ]      && echo "- OP name: ${opname}" >> "$outfile"
[ -n "${platform}" ]       && echo "- Platform: ${platform_display}" >> "$outfile"
[ -n "${abilist}" ]        && echo "- CPU abilist: ${abilist}" >> "$outfile"
[ -n "${display_info}" ]   && echo "- Display: ${display_info}" >> "$outfile"
[ -n "${rearcam_display}" ]  && echo "- Rear camera: ${rearcam_display}" >> "$outfile"
[ -n "${frontcam_display}" ] && echo "- Front camera: ${frontcam_display}" >> "$outfile"
if [ -n "${battery_display}" ]; then
	echo "- Battery: ${battery_display}" >> "$outfile"
elif [ -n "${charging}" ]; then
	echo "- Charging: ${charging}" >> "$outfile"
fi
[ -n "${release}" ]        && echo "- Android version: ${release}" >> "$outfile"
[ -n "${first_api_level}" ] && echo "- First API level: ${first_api_level}" >> "$outfile"
[ -n "${id}" ]             && echo "- Android build: ${id}" >> "$outfile"
[ -n "${display_id}" ] && [ "${clean_display_id}" != "${id}" ] && echo "- Display build: ${display_id}" >> "$outfile"
[ -n "${kernel_version}" ] && echo "- Kernel version: ${kernel_version}" >> "$outfile"
[ -n "${tran_os_name}" ] && [ -n "${xosid}" ]  && echo "- ${tran_os_name} build: ${xosid}" >> "$outfile"
if [ -n "${oplus_ver}" ]; then
    case "${manufacturer,,}" in
        realme) echo "- RealmeUI version: ${oplus_ver}" >> "$outfile" ;;
        oneplus) echo "- OxygenOS version: ${oplus_ver}" >> "$outfile" ;;
        *) echo "- ColorOS version: ${oplus_ver}" >> "$outfile" ;;
    esac
fi
[ -n "${miui_ver}" ]       && echo "- HyperOS/MIUI version: ${miui_ver}" >> "$outfile"
[ -n "${oneui_ver}" ]      && echo "- One UI version: ${oneui_ver}" >> "$outfile"
[ -n "${vivo_ver}" ]       && echo "- Vivo OS version: ${vivo_ver}" >> "$outfile"
[ -n "${sec_patch}" ]      && echo "- Security patch: ${sec_patch}" >> "$outfile"
[ -n "${date}" ]           && echo "- Build date: ${date}" >> "$outfile"
[ -n "${fingerprint}" ]    && echo "- Fingerprint: ${fingerprint}" >> "$outfile"

cat "$outfile"

echo -e "\nrepo: $repo\n"

if [[ "${README_ONLY}" == "true" ]]; then
	if [[ ! -s "${outfile}" ]]; then
		printf "\n  \e[1;31;40m \u2620 Error: Failed To Write %s.\e[0m\n\n" "${outfile}"
		exit 1
	fi
	printf "\nREADME.md generated. Skipping Tree generation & Pushing.\n"
	exit 0
fi

# Generate TWRP Trees
twrpdtout="twrp-device-tree"
if [[ "$is_ab" = true ]]; then
	if [ -f recovery.img ]; then
		printf "Legacy A/B with recovery partition detected...\n"
		twrpimg="recovery.img"
	else
	twrpimg="vendor_boot.img"
	fi
else
	twrpimg="recovery.img"
fi
if [[ -f ${twrpimg} ]]; then
    mkdir -p $twrpdtout
    twrpfstab=""
    for twrpfstab_candidate in \
        "vendor/etc/fstab.${platform,,}" \
        "vendor/etc/fstab.emmc" \
        "odm/etc/fstab.${platform,,}" \
        "odm/etc/fstab.emmc"; do
        [[ -f "${twrpfstab_candidate}" ]] && { twrpfstab="${twrpfstab_candidate}"; break; }
    done
    if [[ -z "${twrpfstab}" ]]; then
        twrpfstab=$(find vendor/etc odm/etc -maxdepth 1 -type f -name 'fstab.*' ! -name '*enableswap*' 2>/dev/null | sort | head -n1)
    fi
    twrpkernel=""
    for twrpkernel_candidate in boot/kernel bootimg/kernel; do
        [[ -s "${twrpkernel_candidate}" ]] && { twrpkernel="${twrpkernel_candidate}"; break; }
    done
    twrp_args=(
        --manufacturer "${manufacturer}"
        --codename "${codename}"
        --brand "${twrp_brand}"
        --model "${product_model:-${transname}}"
        --platform "${platform,,}"
        --fingerprint "${fingerprint}"
        --build-description "${description}"
        --magiskboot "${UTILSDIR}/bin/magiskboot"
    )
    [[ -n "${twrpfstab}" ]] && twrp_args+=(--fstab "${twrpfstab}")
    [[ -n "${twrpkernel}" ]] && twrp_args+=(--kernel "${twrpkernel}")
    uvx --from git+https://github.com/twrpdtgen/twrpdtgen@master python "${UTILSDIR}/twrpdtgen_compat.py" "${twrpimg}" -o $twrpdtout "${twrp_args[@]}"
    if [[ "$?" -eq 0 ]]; then
        [[ ! -e "${twrpdtout}/README.md" ]] && curl https://raw.githubusercontent.com/wiki/SebaUbuntu/TWRP-device-tree-generator/4.-Build-TWRP-from-source.md > ${twrpdtout}/README.md
    elif [[ -f "vendor_boot.img" ]]; then
        uvx --from git+https://github.com/twrpdtgen/twrpdtgen@master python "${UTILSDIR}/twrpdtgen_compat.py" vendor_boot.img -o $twrpdtout "${twrp_args[@]}"
        [[ "$?" -eq 0 && ! -e "${twrpdtout}/README.md" ]] && curl https://raw.githubusercontent.com/wiki/SebaUbuntu/TWRP-device-tree-generator/4.-Build-TWRP-from-source.md > ${twrpdtout}/README.md
    fi
fi

# Remove all .git directories from twrpdtout
[ -d "$twrpdtout" ] && find "$twrpdtout" -type d -name ".git" -exec rm -rf {} +

# copy file names
# Only root can reliably hand ownership back after a loop-mount extraction.
if [[ "$(id -u)" -eq 0 ]]; then
	chown "$(whoami)" ./* -R
fi
chmod -R u+rwX ./* 2>/dev/null || true		#ensure final permissions

# Checksums for preserved low-level firmware, metadata and flashing tools
if [[ -d "${OUTDIR}/firmware" || -d "${OUTDIR}/metadata" || -d "${OUTDIR}/flashing" ]]; then
	printf "Generating SHA256SUMS...\n"
	: > "${OUTDIR}/SHA256SUMS"
	for cksum_dir in firmware metadata flashing; do
		[[ -d "${OUTDIR}/${cksum_dir}" ]] || continue
		(cd "${OUTDIR}" && find "${cksum_dir}" -type f -print0 | sort -z | xargs -0 -r sha256sum) >> "${OUTDIR}/SHA256SUMS"
	done
	(cd "${OUTDIR}" && find . -maxdepth 1 -type f -name '*_dlkm.img' -printf '%f\0' | sort -z | xargs -0 -r sha256sum) >> "${OUTDIR}/SHA256SUMS"
fi

# Regenerate all_files.txt (includes SHA256SUMS when present)
printf "Generating all_files.txt...\n"
find "$OUTDIR" -type f -printf '%P\n' | sort | grep -v ".git/" > "$OUTDIR"/all_files.txt

rm -rf "${WORK_TMPDIR}" 2>/dev/null

if [[ "${MODE}" == "gitlab" || "${MODE}" == "github" ]]; then

	# Shared push helpers (used by both GitLab and GitHub modes)
	retry_push() {
		local attempts=0
		local max_attempts=5
		while ! git push "$@"; do
			attempts=$((attempts + 1))
			if [ "$attempts" -ge "$max_attempts" ]; then
				echo "Failed to push after $max_attempts attempts."
				return 1
			fi
			echo "Retrying push (attempt $attempts of $max_attempts)..."
			sleep 5
		done
	}

	push_lfs_objects() {
		git lfs ls-files --all -l | awk '{print $1}' | xargs -n 1 -P 8 bash -c '
			oid="$1"
			[ -n "$oid" ] || exit 0
			echo "Pushing LFS object: $oid"
			attempts=0
			max_attempts=5
			while ! git lfs push --object-id origin "$oid"; do
				attempts=$((attempts + 1))
				if [ "$attempts" -ge "$max_attempts" ]; then
					echo "Failed to push LFS object $oid after $max_attempts attempts."
					exit 1
				fi
				echo "Retrying LFS object $oid (attempt $attempts of $max_attempts)..."
				sleep 5
			done
			echo "✓ $oid done"
		' _
	}

	cleanup_bloat() {
		local enable_cleanup="${CLEANUP_BLOAT:-${CLEANUP_GAPPS:-true}}"
		if [[ "${enable_cleanup}" != "true" ]]; then
			return 0
		fi
		echo "Auto-detecting and deleting bloatware, deletable apps & Google Apps..."

		# Remove operator and deletable app directories across all partitions
		[ -d "${OUTDIR}/tr_region/operator" ] && rm -rf "${OUTDIR}/tr_region/operator"
		while IFS= read -r dir; do
			[[ -d "${dir}" ]] || continue
			echo "Deleting bloat directory: ${dir}"
			rm -rf "${dir}"
		done < <(find "${OUTDIR}" -type d \( -name "*del-app*" -o -name "*del_app*" -o -name "*data-app*" \) 2>/dev/null)

		# Delete bloatware APKs & APEX packages (Google apps, OEM ad/store services, Chinese third-party bloat)
		local apk
		while IFS= read -r apk; do
			[[ -n "${apk}" ]] || continue
			echo "Deleting: ${apk}"
			rm -f "${apk}"
		done < <(find "${OUTDIR}" -type f \( -name "*.apk" -o -name "*.apex" \) 2>/dev/null | grep -iE "google|gms|velvet|chrome|youtube|ytmusic|gmail|maps|photos|meet|arcore|speechservices|wellbeing|talkback|setupwizard|androidauto|partnersetup|playautoinstall|privatecompute|familylink|phonesky|trichromelibrary|captiveportallogingoogle|documentsuigoogle|networkstackgoogle|heytap|keke|breeno|finshell|oppostore|gamecenter|quickgame|pictorial|instant|assistantscreen|mspservice|oplusgames|mishop|micredit|mipay|migame|mivoice|mab|analytic|vivostore|vivogame|vivopay|bbkservice|baidu|sogou|tencent|alipay|taobao|weibo|bilibili|netease|amap|autonavi|youku|iqiyi|kuaishou|linktowindows")

		# Remove now-empty directories
		find "${OUTDIR}" -type d -empty -delete 2>/dev/null

		# Regenerate all_files.txt after cleanup
		printf "Regenerating all_files.txt...\n"
		find "${OUTDIR}" -type f -printf '%P\n' | sort | grep -v ".git/" > "${OUTDIR}"/all_files.txt
	}

	# Backward compatibility alias
	cleanup_google_apps() {
		cleanup_bloat "$@"
	}


	commit_and_push(){
		local DIRS=(
			"system_ext"
			"product"
			"system_dlkm"
			"odm"
			"odm_dlkm"
			"init_boot"
			"vendor_boot"
			"vendor_dlkm"
			"vendor"
			"system"
			"tr_product"
			"tr_region"
		)

		git add README.md
		git commit -sm "Add README.md for ${description}"
		retry_push -f origin "${branch}" || exit 1

		git lfs install
		# Track large files with LFS. GitHub recommends LFS for files larger than
		# 50 MB (and warns otherwise), so GitHub mode uses a lower threshold.
		lfs_size="+100M"
		lfs_always_track=false
		if [[ "${MODE}" == "github" ]]; then
			# GitHub recommends LFS for files larger than 50 MB (and warns otherwise), so use a
			# lower threshold AND always (re)generate patterns. Otherwise a reused OUTDIR with a
			# stale .gitattributes would skip tracking files between 50 MB and 100 MB.
			lfs_size="+50M"
			lfs_always_track=true
		fi
		if [[ "${lfs_always_track}" == "true" || ! -e ".gitattributes" ]]; then
			find . -type f -not -path ".git/*" -size "${lfs_size}" | \
				sed 's|.*/||' | sort -u | \
				xargs -I{} git lfs track "{}"
		fi
		[ -e ".gitattributes" ] && {
			git add ".gitattributes"
			git commit -sm "Setup Git LFS"
			retry_push -u origin "${branch}" || exit 1
		}

		if find . -type f -name '*.apk' | grep -q .; then
			find . -type f -name '*.apk' -exec git add {} +
			if ! git diff --cached --quiet; then
				git commit -sm "Add apps for ${description}"
				push_lfs_objects || exit 1
				retry_push -u origin "${branch}" || exit 1
			fi
		fi

		for i in "${DIRS[@]}"; do
			[ -d "${i}" ] && git add "${i}"
			[ -d system/"${i}" ] && git add system/"${i}"
			[ -d system/system/"${i}" ] && git add system/system/"${i}"
			[ -d vendor/"${i}" ] && git add vendor/"${i}"

			git commit -sm "Add ${i} for ${description}"
			retry_push -u origin "${branch}" || exit 1
		done

		git add .
		git commit -sm "Add extras for ${description}"
		retry_push -u origin "${branch}" || exit 1
	}

	if [[ "${MODE}" == "gitlab" ]]; then
if [[ -n "${GITLAB_TOKEN}" ]]; then

	GIT_ORG="${GITLAB_GROUP:-$(git config --get user.name)}"	# Set Your Gitlab Group Name

	# Gitlab Vars
	# GITLAB_TOKEN is already sourced from .dumprxenv
	if [[ -z "${GITLAB_INSTANCE}" ]]; then
		GITLAB_INSTANCE="gitlab.com"
	fi
	GITLAB_HOST="https://${GITLAB_INSTANCE}"

	# Check if already dumped or not
	[[ $(curl -sL "${GITLAB_HOST}/${GIT_ORG}/${repo}/-/raw/${branch}/all_files.txt" | grep "all_files.txt") ]] && { printf "Firmware already dumped!\nGo to https://%s/%s/%s/-/tree/%s\n" "${GITLAB_INSTANCE}" "${GIT_ORG}" "${repo}" "${branch}" && exit 1; }

	cleanup_bloat

	# Remove The Journal File Inside System/Vendor
	find . -mindepth 2 -type d -name "\[SYS\]" -exec rm -rf {} \; 2>/dev/null
	printf "\nFinal Repository Should Look Like...\n" && ls -lAog
	printf "\n\nStarting Git Init...\n"

	git init		# Ensure Your GitLab Authorization Before Running This Script
	git config http.postBuffer 524288000		# Local config only — avoids mutating user's global git config
	git checkout -b "${branch}" || { git checkout -b "${incremental}" && export branch="${incremental}"; }
	find . \( -name "*sensetime*" -o -name "*.lic" \) | cut -d'/' -f'2-' >| .gitignore
	[[ ! -s .gitignore ]] && rm .gitignore
	[[ -z "$(git config --get user.email)" ]] && git config user.email "ramanarubp@gmail.com"
	[[ -z "$(git config --get user.name)" ]] && git config user.name "Rama Bondan Prakoso"

	# Create Subgroup
	GRP_ID=$(curl -s --request GET --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" "${GITLAB_HOST}/api/v4/groups/${GIT_ORG}" | jq -r '.id')
	if [[ -z "${GRP_ID}" || "${GRP_ID}" == "null" ]]; then
		printf "Error: Could not find GitLab group '%s'. Check GITLAB_GROUP in .dumprxenv\n" "${GIT_ORG}"
		exit 1
	fi
	mfr_lower=$(echo "${manufacturer}" | tr '[:upper:]' '[:lower:]')
	curl -s --request POST \
	--header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
	--header "Content-Type: application/json" \
	--data '{"name": "'"${manufacturer}"'", "path": "'"${mfr_lower}"'", "visibility": "public", "parent_id": "'"${GRP_ID}"'"}' \
	"${GITLAB_HOST}/api/v4/groups/" > /dev/null

	# Look up ID by name using jq — no temp files, no race conditions
	get_gitlab_id_by_name() {
		# Usage: get_gitlab_id_by_name <api_url> <name_to_match>
		local api_url="$1" match_name="$2"
		curl -s --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" "${api_url}" \
			| jq -r --arg n "${match_name}" '.[] | select(.name == $n) | .id'
	}

	SUBGRP_ID=$(get_gitlab_id_by_name "${GITLAB_HOST}/api/v4/groups/${GIT_ORG}/subgroups" "${manufacturer}")
	if [[ -z "${SUBGRP_ID}" ]]; then
		printf "Error: Could not find subgroup for manufacturer '%s'\n" "${manufacturer}"
		exit 1
	fi

	# Create Repository
	curl -s \
	--header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
	-X POST \
	"${GITLAB_HOST}/api/v4/projects?name=${codename}&namespace_id=${SUBGRP_ID}&visibility=public" > /dev/null

	# Get Project/Repo ID — reuse the same jq-based lookup
	PROJECT_ID=$(get_gitlab_id_by_name "${GITLAB_HOST}/api/v4/groups/${SUBGRP_ID}/projects" "${codename}")
	if [[ -z "${PROJECT_ID}" ]]; then
		printf "Error: Could not find project '%s' in subgroup %s\n" "${codename}" "${SUBGRP_ID}"
		exit 1
	fi

	# Commit and Push
	# Pushing via HTTPS doesn't work on GitLab for Large Repos (it's an issue with gitlab for large repos)
	# NOTE: Your SSH Keys Needs to be Added to your Gitlab Instance
	git remote add origin "git@${GITLAB_INSTANCE}:${GIT_ORG}/${repo}.git"

	# Ensure the target repo visibility
	REPO_DESC="${codename}"
	[[ -n "${transname}" ]] && REPO_DESC="${transname}"
	curl --request PUT --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" --url "${GITLAB_HOST}/api/v4/projects/${PROJECT_ID}" --data "visibility=${REPO_VISIBILITY}" --data-urlencode "description=${REPO_DESC}"
	printf "\n"

	printf "\nPushing to %s via SSH...\nBranch:%s\n" "${GITLAB_HOST}/${GIT_ORG}/${repo}.git" "${branch}"
	commit_and_push

	# Update the Default Branch
	curl	--request PUT \
		--header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
		--url "${GITLAB_HOST}/api/v4/projects/${PROJECT_ID}" \
		--data "default_branch=${branch}"
	printf "\n"

	# Tree link used by the shared Telegram notification below
	REPO_TREE_URL="${GITLAB_HOST}/${GIT_ORG}/${repo}/-/tree/${branch}/"
	REPO_TREE_LABEL="GitLab Tree"

else
	printf "GitLab mode selected but gitlab token is missing.\n"
	exit 1
fi
elif [[ "${MODE}" == "github" ]]; then
if [[ -n "${GITHUB_TOKEN}" ]]; then

	# GitHub Vars
	# GITHUB_TOKEN is already sourced from .dumprxenv
	GH_API="https://api.github.com"
	if [[ -n "${GITHUB_ORG}" ]]; then
		GIT_ORG="${GITHUB_ORG}"
	else
		GH_AUTH_JSON="$(curl -s -H "Authorization: token ${GITHUB_TOKEN}" "${GH_API}/user")"
		GIT_ORG="$(printf '%s' "${GH_AUTH_JSON}" | jq -r '.login')"
		if [[ -z "${GIT_ORG}" || "${GIT_ORG}" == "null" ]]; then
			printf "Error: GitHub authentication failed. API says: %s\n" "$(printf '%s' "${GH_AUTH_JSON}" | jq -r '.message // "could not resolve user from GITHUB_TOKEN"' 2>/dev/null)"
			printf "Check GITHUB_TOKEN in %s/.dumprxenv — it may be expired, revoked, or mistyped.\n" "${PROJECT_DIR}"
			exit 1
		fi
	fi
	[[ -z "${GIT_ORG}" || "${GIT_ORG}" == "null" ]] && { printf "Error: Could not determine GitHub user/org from GITHUB_TOKEN/GITHUB_ORG\n"; exit 1; }

	# GitHub has no nested namespaces, so each dump maps to a single repo.
	# Keep the codename's original casing and append a "_dump" suffix (spaces -> "-").
	GH_REPO="$(printf "%s_dump" "${codename}" | tr ' ' '-')"

	# Shared repo description (GitHub equivalent)
	REPO_DESC="${codename}"
	[[ -n "${transname}" ]] && REPO_DESC="${transname}"

	# GitHub visibility -> private boolean + visibility string
	if [[ "${REPO_VISIBILITY}" == "public" ]]; then
		GH_VISIBILITY="public"
		GH_PRIVATE="false"
	else
		GH_VISIBILITY="private"
		GH_PRIVATE="true"
	fi

	# Check if already dumped or not
	[[ $(curl -sL "https://raw.githubusercontent.com/${GIT_ORG}/${GH_REPO}/${branch}/all_files.txt" | grep "all_files.txt") ]] && { printf "Firmware already dumped!\nGo to https://github.com/%s/%s/tree/%s\n" "${GIT_ORG}" "${GH_REPO}" "${branch}" && exit 1; }

	cleanup_bloat

	# Remove The Journal File Inside System/Vendor
	find . -mindepth 2 -type d -name "\[SYS\]" -exec rm -rf {} \; 2>/dev/null
	printf "\nFinal Repository Should Look Like...\n" && ls -lAog
	printf "\n\nStarting Git Init...\n"

	git init		# Ensure your GitHub authorization before running this script
	git config http.postBuffer 524288000		# Local config only — avoids mutating user's global git config
	git checkout -b "${branch}" || { git checkout -b "${incremental}" && export branch="${incremental}"; }
	find . \( -name "*sensetime*" -o -name "*.lic" \) | cut -d'/' -f'2-' >| .gitignore
	[[ ! -s .gitignore ]] && rm .gitignore
	[[ -z "$(git config --get user.email)" ]] && git config user.email "ramanarubp@gmail.com"
	[[ -z "$(git config --get user.name)" ]] && git config user.name "Rama Bondan Prakoso"

	# Create Repository (org-owned if GITHUB_ORG is set, otherwise a personal repo)
	if [[ -n "${GITHUB_ORG}" ]]; then
		curl -s -X POST \
			-H "Authorization: token ${GITHUB_TOKEN}" \
			-A "DumprX" \
			-d '{"name":"'"${GH_REPO}"'","description":"'"${REPO_DESC}"'","visibility":"'"${GH_VISIBILITY}"'","private":'"${GH_PRIVATE}"',"has_wiki":false,"has_projects":false}' \
			"${GH_API}/orgs/${GIT_ORG}/repos" > /dev/null
	else
		curl -s -X POST \
			-H "Authorization: token ${GITHUB_TOKEN}" \
			-A "DumprX" \
			-d '{"name":"'"${GH_REPO}"'","description":"'"${REPO_DESC}"'","visibility":"'"${GH_VISIBILITY}"'","private":'"${GH_PRIVATE}"',"has_wiki":false,"has_projects":false}' \
			"${GH_API}/user/repos" > /dev/null
	fi

	# Commit and Push via SSH
	# NOTE: Your SSH Keys Needs to be Added to your GitHub account
	git remote add origin "git@github.com:${GIT_ORG}/${GH_REPO}.git"

	# Ensure the target repo description & visibility
	curl -s -X PATCH \
		-H "Authorization: token ${GITHUB_TOKEN}" \
		-A "DumprX" \
		-d '{"description":"'"${REPO_DESC}"'","visibility":"'"${GH_VISIBILITY}"'"}' \
		"${GH_API}/repos/${GIT_ORG}/${GH_REPO}" > /dev/null
	printf "\n"

	printf "\nPushing to %s via SSH...\nBranch:%s\n" "https://github.com/${GIT_ORG}/${GH_REPO}.git" "${branch}"
	commit_and_push

	# Set the Default Branch
	curl -s -X PATCH \
		-H "Authorization: token ${GITHUB_TOKEN}" \
		-A "DumprX" \
		-d "{\"default_branch\":\"${branch}\"}" \
		"${GH_API}/repos/${GIT_ORG}/${GH_REPO}" > /dev/null
	printf "\n"

	# Tree link used by the shared Telegram notification below
	REPO_TREE_URL="https://github.com/${GIT_ORG}/${GH_REPO}/tree/${branch}/"
	REPO_TREE_LABEL="GitHub Tree"

else
	printf "GitHub mode selected but github token is missing.\n"
	exit 1
fi
fi

# Telegram channel post (shared by GitLab and GitHub modes once a push succeeded)
	if [[ -n "${TG_TOKEN}" ]]; then
	if [[ -n "${TG_CHAT}" ]]; then		# TG Channel ID
		CHAT_ID="${TG_CHAT}"
	else
		CHAT_ID="@DumprXDumps"
	fi
	printf "Sending telegram notification...\n"
	printf "<blockquote><b>FIRMWARE DUMP INFO</b></blockquote>" >| "${OUTDIR}"/tg.html
	{
		printf "\n<b>Brand: %s</b>" "<code>${manufacturer}</code>"
		printf "\n<b>Model: %s</b>" "<code>${codename}</code>"
		[ ! -z "${transname}" ] && printf "\n<b>Transsion name: %s</b>" "<code>${transname}</code>"
		[ ! -z "${xiaominame}" ] && printf "\n<b>Xiaomi name: %s</b>" "<code>${xiaominame}</code>"
		[ ! -z "${motoname}" ] && printf "\n<b>Moto name: %s</b>" "<code>${motoname}</code>"
		[ ! -z "${opname}" ] && printf "\n<b>OP name: %s</b>" "<code>${opname}</code>"
		[ ! -z "${platform}" ] && printf "\n<b>Platform: %s</b>" "<code>${platform_display}</code>"
		[ ! -z "${abilist}" ] && printf "\n<b>CPU abilist: %s</b>" "<code>${abilist}</code>"
		[ ! -z "${display_info}" ] && printf "\n<b>Display: %s</b>" "<code>${display_info}</code>"
		[ ! -z "${rearcam_display}" ] && printf "\n<b>Rear camera: %s</b>" "<code>${rearcam_display}</code>"
		[ ! -z "${frontcam_display}" ] && printf "\n<b>Front camera: %s</b>" "<code>${frontcam_display}</code>"
		if [ -n "${battery_display}" ]; then
			printf "\n<b>Battery: %s</b>" "<code>${battery_display}</code>"
		elif [ -n "${charging}" ]; then
			printf "\n<b>Charging: %s</b>" "<code>${charging}</code>"
		fi
		printf "\n<b>Android ver: %s</b>" "<code>${release}</code>"
		[ ! -z "${first_api_level}" ] && printf "\n<b>First API: %s</b>" "<code>${first_api_level}</code>"
		printf "\n<b>Android build: %s</b>" "<code>${id}</code>"
		[ ! -z "${display_id}" ] && [ "${clean_display_id}" != "${id}" ] && printf "\n<b>Display build: %s</b>" "<code>${display_id}</code>"
		[ ! -z "${tran_os_name}" ] && [ ! -z "${xosid}" ] && printf "\n<b>%s build: %s</b>" "${tran_os_name}" "<code>${xosid}</code>"
		if [ -n "${oplus_ver}" ]; then
			case "${manufacturer,,}" in
				realme) printf "\n<b>RealmeUI ver: %s</b>" "<code>${oplus_ver}</code>" ;;
				oneplus) printf "\n<b>OxygenOS ver: %s</b>" "<code>${oplus_ver}</code>" ;;
				*) printf "\n<b>ColorOS ver: %s</b>" "<code>${oplus_ver}</code>" ;;
			esac
		fi
		[ ! -z "${miui_ver}" ] && printf "\n<b>HyperOS/MIUI ver: %s</b>" "<code>${miui_ver}</code>"
		[ ! -z "${oneui_ver}" ] && printf "\n<b>One UI ver: %s</b>" "<code>${oneui_ver}</code>"
		[ ! -z "${vivo_ver}" ] && printf "\n<b>Vivo OS ver: %s</b>" "<code>${vivo_ver}</code>"
		printf "\n<b>Security patch: %s</b>" "<code>${sec_patch}</code>"
		[ ! -z "${date}" ] && printf "\n<b>Build date: %s</b>" "<code>${date}</code>"
		[ ! -z "${kernel_version}" ] && printf "\n<b>Kernel ver: %s</b>" "<code>${kernel_version}</code>"
		printf "\n<b>Fingerprint: %s</b>" "<code>${fingerprint}</code>"
		[ ! -z "${REPO_TREE_URL}" ] && printf "\n<a href=\"%s\">%s</a>" "${REPO_TREE_URL}" "${REPO_TREE_LABEL:-Repository Tree}"
	} >> "${OUTDIR}"/tg.html
	TEXT=$(< "${OUTDIR}"/tg.html)
	rm -rf "${OUTDIR}"/tg.html
	curl -s "https://api.telegram.org/bot${TG_TOKEN}/sendmessage" --data "text=${TEXT}&chat_id=${CHAT_ID}&parse_mode=HTML&disable_web_page_preview=True" || printf "Telegram Notification Sending Error.\n"
fi

else
	printf "Dumping done locally.\n"
	exit
fi
