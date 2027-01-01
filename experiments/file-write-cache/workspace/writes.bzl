"""File-write and template-expansion actions for the file-write cache experiment."""

def _file_writes_impl(ctx):
    outputs = []
    for index in range(ctx.attr.count):
        line = "%s %d " % (ctx.label.name, index)
        body = (line * (ctx.attr.size // len(line) + 1))[:ctx.attr.size]

        stem = "%s/%s" % (ctx.label.name, ("000" + str(index))[-4:])
        written = ctx.actions.declare_file(stem + "_write.txt")
        ctx.actions.write(output = written, content = body)

        expanded = ctx.actions.declare_file(stem + "_template.txt")
        ctx.actions.expand_template(
            template = ctx.file.template,
            output = expanded,
            substitutions = {
                "{BODY}": body,
                "{INDEX}": str(index),
                "{NAME}": ctx.label.name,
            },
        )
        outputs += [written, expanded]
    return [DefaultInfo(files = depset(outputs))]

file_writes = rule(
    implementation = _file_writes_impl,
    attrs = {
        "count": attr.int(mandatory = True),
        "size": attr.int(mandatory = True),
        "template": attr.label(allow_single_file = True, mandatory = True),
    },
)
