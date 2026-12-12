#!/usr/bin/env python3
"""
Robinhood Kernel - add the ADIOS I/O scheduler to a GKI 6.1 tree.

Usage: adios.py <adios_patch> <common_dir>
"""
import re
import sys

patch, common = sys.argv[1], sys.argv[2]
blk = common + "/block"

# 1) block/adios.c from the upstream patch
out, take = [], False
for line in open(patch):
    if line.startswith("+++ b/block/adios.c"):
        take = True
        continue
    if take and line.startswith("diff --git"):
        break
    if not take or line.startswith("@@") or line.startswith("\\ No newline"):
        continue
    out.append(line[1:] if line.startswith("+") else line)
src = "".join(out)
assert "ADIOS_VERSION" in src, "adios.c not found in patch"


def sub(old, new, count=1):
    global src
    assert old in src, "not found: " + old[:60]
    src = src.replace(old, new, count)


# 2) 6.1 block layer
sub('#include "blk-mq-sched.h"\n',
    '#include "blk-mq-sched.h"\n\n'
    '#ifndef BLK_MQ_INSERT_AT_HEAD\n#define BLK_MQ_INSERT_AT_HEAD 1U\n#endif\n')
src = src.replace("blk_insert_t", "unsigned int")
src, n = re.subn(
    r"(static void adios_insert_requests\(struct blk_mq_hw_ctx \*hctx,\s*struct list_head \*list,\s*)unsigned int insert_flags\) \{\n",
    r"\1bool at_head) {\n\tunsigned int insert_flags = at_head ? BLK_MQ_INSERT_AT_HEAD : 0;\n",
    src)
assert n == 1, "adios_insert_requests"
# 6.1 sbitmap takes shallow_depth per word (like mq-deadline's dd_to_word_depth)
sub("\tdata->shallow_depth = ad->async_depth;\n",
    "\t{\n\t\tstruct sbitmap_queue *bt = &data->hctx->sched_tags->bitmap_tags;\n"
    "\t\tconst unsigned int nrr = data->q->nr_requests;\n\n"
    "\t\tdata->shallow_depth = ((ad->async_depth << bt->sb.shift) + nrr - 1) / nrr;\n\t}\n")
sub("sbitmap_queue_min_shallow_depth(&tags->bitmap_tags, ad->async_depth);",
    "sbitmap_queue_min_shallow_depth(&tags->bitmap_tags, 1);")
sub("timer_shutdown_sync(", "del_timer_sync(")
# 6.1 calls completed_request for every RQF_ELV request, including flush
# requests that never got ADIOS data (RQF_ELVPRIV not set).
sub("static void adios_completed_request(struct request *rq, u64 now) {\n",
    "static void adios_completed_request(struct request *rq, u64 now) {\n"
    "\tif (!(rq->rq_flags & RQF_ELVPRIV))\n\t\treturn;\n\n")
sub("!!(q->limits.features & BLK_FEAT_ROTATIONAL)", "!blk_queue_nonrot(q)")
for bad in ("BLK_FEAT_", "timer_shutdown", "blk_insert_t"):
    assert bad not in src, bad
open(blk + "/adios.c", "w").write(src)

# 3) Kconfig and Makefile
k = open(blk + "/Kconfig.iosched").read()
if "MQ_IOSCHED_ADIOS" not in k:
    add = ("config MQ_IOSCHED_ADIOS\n\ttristate \"Adaptive Deadline I/O scheduler\"\n\tdefault y\n"
           "\thelp\n\t  Adaptive Deadline I/O Scheduler (ADIOS).\n\n"
           "config MQ_IOSCHED_DEFAULT_ADIOS\n\tbool \"ADIOS as default MQ I/O scheduler\"\n"
           "\tdepends on MQ_IOSCHED_ADIOS=y\n\tdefault y\n\n")
    k = k.replace("config IOSCHED_BFQ", add + "config IOSCHED_BFQ", 1)
    assert "MQ_IOSCHED_ADIOS" in k
    open(blk + "/Kconfig.iosched", "w").write(k)
m = open(blk + "/Makefile").read()
if "adios.o" not in m:
    m2 = re.sub(r"(obj-\$\(CONFIG_MQ_IOSCHED_KYBER\)\s*\+= kyber-iosched\.o\n)",
                r"\1obj-$(CONFIG_MQ_IOSCHED_ADIOS)\t+= adios.o\n", m, count=1)
    assert m2 != m, "Makefile"
    open(blk + "/Makefile", "w").write(m2)

# 4) default scheduler: ADIOS for every blk-mq queue
e = open(blk + "/elevator.c").read()
if "CONFIG_MQ_IOSCHED_DEFAULT_ADIOS" not in e:
    start = e.index("elevator_get_default(")
    end = e.index("\n}\n", start)
    fn = e[start:end]
    mq = re.search(r"\treturn (elevator_(?:find_)?get\(.*?)\"mq-deadline\"(.*?)\);", fn)
    assert mq, "mq-deadline default not found"
    ins = ("#ifdef CONFIG_MQ_IOSCHED_DEFAULT_ADIOS\n\treturn %s\"adios\"%s);\n#endif\n"
           % (mq.group(1), mq.group(2)))
    # same place as upstream ADIOS: before the nr_hw_queues check
    i = start + fn.index("\tif (q->nr_hw_queues != 1")
    e = e[:i] + ins + e[i:]
    open(blk + "/elevator.c", "w").write(e)
print("ADIOS added")
