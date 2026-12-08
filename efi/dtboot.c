/* SPDX-License-Identifier: BSD-2-Clause */
/* Copyright embeddedTS */
#include <efi.h>
#include <efilib.h>
#include <libfdt.h>
extern unsigned char *SHA256(const unsigned char *, size_t, unsigned char *);
#define SHA256_DIGEST_LENGTH 32
#include "build_options.h"

#define MAX_FIT_SIZE (8U * 1024U * 1024U)
#define FIXUP_AND_RESERVE 3

/* EFI_DTB_TABLE_GUID */
static EFI_GUID fdt_guid = {0xb1b621d5,0xf19c,0x41a5,{0x83,0x0b,0xd9,0x15,0x2c,0x69,0xaa,0xe0}};

/* EFI_DT_FIXUP_PROTOCOL_GUID */
static EFI_GUID fixup_guid = {0xe617d64c,0xfe08,0x46da,{0xf4,0xdc,0xbb,0xd5,0x87,0x0c,0x73,0x00}};

struct dt_fixup {
	UINT64 revision;
	EFI_STATUS (EFIAPI *fixup)(struct dt_fixup *, VOID *, UINTN *, UINT32);
};

static const char *string_property(const void *fdt, int node, const char *name)
{
	int size;
	const char *value = fdt_getprop(fdt, node, name, &size);
	return value && size > 0 && memchr(value, 0, (size_t)size) ? value : NULL;
}

static const void *choose_dtb(const void *fit, const void *firmware_fdt,
			      const char **selected_name)
{
	int images = fdt_path_offset(fit, "/images");
	int node;
	const char *firmware_compatible = string_property(firmware_fdt, 0, "compatible");

	if (images < 0 || !firmware_compatible)
		return NULL;

	fdt_for_each_subnode(node, fit, images) {
		const char *compatible;
		int size;
		const void *data = fdt_getprop(fit, node, "data", &size);
		void *dtb;

		if (!data || size <= 0)
			continue;
		/* FIT properties can be less aligned than a DTB requires. */
		dtb = AllocatePool(size);
		if (!dtb)
			return NULL;
		memmove(dtb, data, size);
		compatible = fdt_check_full(dtb, size) ? NULL :
			string_property(dtb, 0, "compatible");
		if (compatible && !strcmp(compatible, firmware_compatible)) {
			FreePool(dtb);
			*selected_name = fdt_get_name(fit, node, NULL);
			return data;
		}
		FreePool(dtb);
	}
	return NULL;
}

static EFI_STATUS read_file(EFI_FILE *root, CHAR16 *path, UINTN limit,
			    void **content, UINTN *size)
{
	EFI_FILE *file;
	EFI_STATUS status;
	UINT64 length;

	*content = NULL;
	status = root->Open(root, &file, path, EFI_FILE_MODE_READ, 0);
	if (EFI_ERROR(status))
		return status;
	status = file->SetPosition(file, ~(UINT64)0);
	if (!EFI_ERROR(status))
		status = file->GetPosition(file, &length);
	if (!EFI_ERROR(status))
		status = file->SetPosition(file, 0);
	if (!EFI_ERROR(status)) {
		if (!length || length > limit) {
			status = EFI_BAD_BUFFER_SIZE;
		} else {
			*size = length;
			*content = AllocatePool(*size);
			if (!*content)
				status = EFI_OUT_OF_RESOURCES;
			else {
				status = file->Read(file, size, *content);
				if (!EFI_ERROR(status) && *size != length)
					status = EFI_BAD_BUFFER_SIZE;
			}
		}
	}
	file->Close(file);
	if (EFI_ERROR(status) && *content) {
		FreePool(*content);
		*content = NULL;
	}
	return status;
}

#ifdef HAVE_TRUSTED_DTB_KEYS
#include <openssl/obj_mac.h>

/* OpenSSL interfaces supplied by the shim build libraries. */
typedef struct rsa_st RSA;
extern RSA *d2i_RSAPublicKey(RSA **key, const unsigned char **der, long len);
extern int RSA_size(const RSA *key);
extern int RSA_verify(int type, const unsigned char *digest, unsigned int digest_size,
		      const unsigned char *signature, unsigned int signature_size, RSA *key);
extern void RSA_free(RSA *key);

static BOOLEAN signed_fit(EFI_FILE *root, const unsigned char *digest)
{
	void *signature;
	UINTN signature_size;
	UINTN i;

	if (EFI_ERROR(read_file(root, L"\\EFI\\sprout\\dtbs.itb.sig", 512,
				&signature, &signature_size)))
		return FALSE;

	for (i = 0; i < sizeof(trusted_dtb_keys) / sizeof(trusted_dtb_keys[0]); i++) {
		const unsigned char *der = trusted_dtb_keys[i].der;
		RSA *key = d2i_RSAPublicKey(NULL, &der, trusted_dtb_keys[i].size);
		BOOLEAN valid;

		if (!key)
			continue;
		valid = signature_size >= 256 && signature_size == (UINTN)RSA_size(key) &&
			RSA_verify(NID_sha256, digest, SHA256_DIGEST_LENGTH,
				   signature, signature_size, key) == 1;
		RSA_free(key);
		if (valid) {
			FreePool(signature);
			return TRUE;
		}
	}
	FreePool(signature);
	return FALSE;
}
#endif

static BOOLEAN trusted_fit(EFI_FILE *root, const void *fit, UINTN size)
{
	UINT8 secure_boot;
	UINTN variable_size = sizeof(secure_boot);
	unsigned char digest[SHA256_DIGEST_LENGTH];

	/* Skip authentication only when firmware explicitly reports it disabled. */
	if (RT->GetVariable(L"SecureBoot", &EfiGlobalVariable, NULL,
			    &variable_size, &secure_boot) == EFI_SUCCESS &&
	    variable_size == sizeof(secure_boot) && secure_boot == 0)
		return TRUE;

	if (!SHA256(fit, size, digest))
		return FALSE;
	if (!memcmp(digest, expected_digest, sizeof(digest)))
		return TRUE;
#ifdef HAVE_TRUSTED_DTB_KEYS
	return signed_fit(root, digest);
#else
	return FALSE;
#endif
}

static EFI_STATUS apply_overlays(const void *firmware, const void *fit, void *base)
{
	int chosen = fdt_path_offset(firmware, "/chosen");
	int images = fdt_path_offset(fit, "/images");
	int count, index;

	if (chosen == -FDT_ERR_NOTFOUND)
		return EFI_SUCCESS;
	count = fdt_stringlist_count(firmware, chosen, "u-boot,overlays");
	if (count == -FDT_ERR_NOTFOUND)
		return EFI_SUCCESS;
	if (count < 0)
		return EFI_LOAD_ERROR;

	for (index = 0; index < count; index++) {
		const char *name = fdt_stringlist_get(firmware, chosen, "u-boot,overlays", index, NULL);
		int node = name ? fdt_subnode_offset(fit, images, name) : -FDT_ERR_BADVALUE;
		int size, ret;
		const void *data;
		void *overlay;

		if (node == -FDT_ERR_NOTFOUND) {
			Print(L"Sprout DT boot: overlay absent: %a\r\n", name);
			continue;
		}
		if (node < 0)
			return EFI_LOAD_ERROR;
		data = fdt_getprop(fit, node, "data", &size);
		if (!data || size <= 0)
			return EFI_LOAD_ERROR;
		overlay = AllocatePool(size);
		if (!overlay)
			return EFI_OUT_OF_RESOURCES;
		memmove(overlay, data, size);
		ret = fdt_check_full(overlay, size);
		if (!ret)
			ret = fdt_overlay_apply(base, overlay);
		FreePool(overlay);
		if (ret) {
			Print(L"Sprout DT boot: overlay failed: %a (%d)\r\n", name, ret);
			return EFI_LOAD_ERROR;
		}
		Print(L"Sprout DT boot: overlay applied: %a\r\n", name);
	}
	return EFI_SUCCESS;
}

EFI_STATUS EFIAPI efi_main(EFI_HANDLE image, EFI_SYSTEM_TABLE *table)
{
	EFI_LOADED_IMAGE *loaded;
	EFI_FILE *root;
	EFI_HANDLE next_image = NULL;
	EFI_DEVICE_PATH *next_path;
	EFI_STATUS status;
	struct dt_fixup *fixup;
	void *firmware_fdt = NULL;
	void *fit = NULL;
	void *selected_copy = NULL;
	const void *selected = NULL;
	const char *selected_name;
	UINTN capacity, fit_size;

	InitializeLib(image, table);
	status = BS->HandleProtocol(image, &LoadedImageProtocol, (void **)&loaded);
	if (EFI_ERROR(status))
		return status;
	status = LibGetSystemConfigurationTable(&fdt_guid, &firmware_fdt);
	if (EFI_ERROR(status) || !firmware_fdt || fdt_check_header(firmware_fdt))
		return EFI_NOT_FOUND;
	root = LibOpenRoot(loaded->DeviceHandle);
	if (!root)
		return EFI_NOT_FOUND;
	status = read_file(root, L"\\EFI\\sprout\\dtbs.itb", MAX_FIT_SIZE, &fit, &fit_size);
	if (!EFI_ERROR(status) && !trusted_fit(root, fit, fit_size))
		status = EFI_SECURITY_VIOLATION;
	root->Close(root);
	if (EFI_ERROR(status))
		goto done;
	if (fdt_check_full(fit, fit_size)) {
		status = EFI_LOAD_ERROR;
		goto done;
	}
	selected = choose_dtb(fit, firmware_fdt, &selected_name);
	if (!selected) {
		status = EFI_NOT_FOUND;
		goto done;
	}
	capacity = fdt_totalsize(fit) + 32768;
	selected_copy = AllocatePool(capacity);
	if (!selected_copy) {
		status = EFI_OUT_OF_RESOURCES;
		goto done;
	}
	memmove(selected_copy, selected, fdt_totalsize(selected));
	if (fdt_open_into(selected_copy, selected_copy, capacity)) {
		status = EFI_LOAD_ERROR;
		goto done;
	}
	status = apply_overlays(firmware_fdt, fit, selected_copy);
	if (EFI_ERROR(status))
		goto done;
	status = BS->LocateProtocol(&fixup_guid, NULL, (VOID **)&fixup);
	if (EFI_ERROR(status))
		goto done;
	status = fixup->fixup(fixup, selected_copy, &capacity, FIXUP_AND_RESERVE);
	if (EFI_ERROR(status))
		goto done;
	status = BS->InstallConfigurationTable(&fdt_guid, selected_copy);
	if (EFI_ERROR(status))
		goto done;
	Print(L"Sprout DT boot: selected %a, loading %s.\r\n", selected_name, next_payload);
	next_path = FileDevicePath(loaded->DeviceHandle, next_payload);
	if (!next_path) {
		status = EFI_OUT_OF_RESOURCES;
	} else {
		status = BS->LoadImage(FALSE, image, next_path, NULL, 0, &next_image);
		FreePool(next_path);
		if (!EFI_ERROR(status))
			status = BS->StartImage(next_image, NULL, NULL);
	}
	BS->InstallConfigurationTable(&fdt_guid, firmware_fdt);
done:
	if (selected_copy)
		FreePool(selected_copy);
	if (fit)
		FreePool(fit);
	if (EFI_ERROR(status))
		Print(L"Sprout DT boot: boot failed: %r\r\n", status);
	return status;
}
