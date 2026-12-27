from plan_summary import summarize


def plan(*changes):
    return {
        "resource_changes": [
            {"address": address, "change": {"actions": actions}} for address, actions in changes
        ]
    }


def test_no_op_and_read_are_not_changes():
    assert "no changes" in summarize(plan(("a.x", ["no-op"]), ("b.x", ["read"])), "dev")


def test_replacement_is_called_out_before_additions():
    text = summarize(plan(("a.new", ["create"]), ("b.lb", ["delete", "create"])), "prod")
    assert "1 replaced, 1 added" in text
    assert text.index("b.lb") < text.index("a.new")


def test_new_task_definition_is_routine():
    changes = {"actions": ["create", "delete"]}
    resource = {"address": "t.app", "type": "aws_ecs_task_definition", "change": changes}
    assert "1 changed" in summarize({"resource_changes": [resource]}, "dev")


def test_removal_is_flagged():
    assert "⚠️ Removed" in summarize(plan(("a.x", ["delete"])), "prod")
