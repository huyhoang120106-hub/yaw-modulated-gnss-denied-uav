function in = e1_in_box(c, box)
%E1_IN_BOX True if the E1 condition c satisfies every clause of box (struct array: field, op, val).
%   op '<=' / '>=' on a numeric field (|drag_u| for field 'abs_drag_u'), '==' on a string or logical.
in = true;
for j = 1:numel(box)
    b = box(j);
    if strcmp(b.field, 'abs_drag_u')
        x = abs(c.drag_u);
    else
        x = c.(b.field);
    end
    switch b.op
        case '<='
            in = in && x <= b.val;
        case '>='
            in = in && x >= b.val;
        case '=='
            if ischar(x)
                in = in && strcmp(x, b.val);
            else
                in = in && isequal(x, b.val);
            end
    end
end
end
