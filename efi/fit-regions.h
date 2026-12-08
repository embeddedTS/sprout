/* SPDX-License-Identifier: BSD-2-Clause */
struct fdt_region {
	int offset;
	int size;
};

int fdt_find_regions(const void *fdt, char *const inc[], int inc_count,
		     char *const exc_prop[], int exc_prop_count,
		     struct fdt_region region[], int max_regions,
		     char *path, int path_len, int add_string_tab);
