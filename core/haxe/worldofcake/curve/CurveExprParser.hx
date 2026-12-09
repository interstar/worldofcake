package worldofcake.curve;

class PNode {
  public var name:String;
  public var text:String;
  public var start:Int;
  public var end:Int;
  public var children:Array<PNode>;

  public function new(
    name:String,
    text:String,
    start:Int,
    end:Int,
    children:Array<PNode>
  ) {
    this.name = name;
    this.text = text;
    this.start = start;
    this.end = end;
    this.children = children;
  }

  public function toString():String {
    return _toString("");
  }

  function _toString(indent:String):String {
    var res = indent + name + " (" + start + "-" + end + ") " + (text != null ? "\"" + text + "\"" : "");
    if (children != null && children.length > 0) {
      for (child in children) {
        res += "\n" + child._toString(indent + "  ");
      }
    }
    return res;
  }
}

class ParseError {
  public var pos:Int;
  public var expected:Array<String>;

  public function new(pos:Int, expected:Array<String>) {
    this.pos = pos;
    this.expected = expected;
  }

  public function toString():String {
    return "Parse error at " + pos + ", expected: " + expected.join(", ");
  }

  public function update(other:ParseError) {
    if (other == null) return;
    if (other.pos > pos) {
      pos = other.pos;
      expected = other.expected.copy();
    } else if (other.pos == pos) {
      for (e in other.expected) {
        if (expected.indexOf(e) == -1) expected.push(e);
      }
    }
  }
}

class ParseResult {
  public var ok:Bool;
  public var pos:Int;
  public var node:PNode;
  public var error:ParseError;

  public function new(ok:Bool, pos:Int, node:PNode, error:ParseError) {
    this.ok = ok;
    this.pos = pos;
    this.node = node;
    this.error = error;
  }
}


class CurveExprParser {
  var input:String;
  public function new(input:String) {
    this.input = input;
  }

  public function parse():ParseResult {
    this.farthestError = new ParseError(-1, []);
    var r = parse_Curve(0);
    if (r.ok && r.pos < input.length) {
      r = fail(r.pos, "end of input");
    }
    if (!r.ok) {
      r.error = this.farthestError;
    }
    return r;
  }

  var farthestError:ParseError;

  function success(pos:Int, node:PNode):ParseResult {
    return new ParseResult(true, pos, node, null);
  }

  function fail(pos:Int, expected:String):ParseResult {
    var err = new ParseError(pos, [expected]);
    this.farthestError.update(err);
    return new ParseResult(false, pos, null, err);
  }

  function parse_Curve(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse__(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  var r3 = parse_YPrefix(pos);
  if (!r3.ok) return r3;
  pos = r3.pos;
  if (r3.node != null) {
    if (r3.node.name == "_inline") {
      for (c in r3.node.children) children.push(c);
    } else {
      children.push(r3.node);
    }
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r1 = parse_opt2(pos);
    if (r1.ok) {
      pos = r1.pos;
      for (c in r1.node.children) children.push(c);
    }

    var r3 = parse_Sum(pos);
    if (!r3.ok) return r3;
    pos = r3.pos;
    if (r3.node != null) {
      if (r3.node.name == "_inline") {
        for (c in r3.node.children) children.push(c);
      } else {
        children.push(r3.node);
      }
    }

    var r4 = parse__(pos);
    if (!r4.ok) return r4;
    pos = r4.pos;
    if (r4.node != null) {
      if (r4.node.name == "_inline") {
        for (c in r4.node.children) children.push(c);
      } else {
        children.push(r4.node);
      }
    }
    return success(pos, new PNode("Curve", input.substring(start, pos), start, pos, children));
  }

  function parse_YPrefix(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "y") {
      children.push(new PNode("_literal", "y", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"y"');
    }

    var r0 = parse__(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    if (input.substr(pos, 1) == "=") {
      children.push(new PNode("_literal", "=", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"="');
    }

    var r1 = parse__(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }
    return success(pos, null);
  }

  function parse_Sum(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_Product(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var parse_loop3 = function(pos:Int):ParseResult {
  var children = [];
  var r4 = parse__(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  if (r4.node != null) {
    if (r4.node.name == "_inline") {
      for (c in r4.node.children) children.push(c);
    } else {
      children.push(r4.node);
    }
  }

  var r5 = parse_AddOp(pos);
  if (!r5.ok) return r5;
  pos = r5.pos;
  if (r5.node != null) {
    if (r5.node.name == "_inline") {
      for (c in r5.node.children) children.push(c);
    } else {
      children.push(r5.node);
    }
  }

  var r6 = parse__(pos);
  if (!r6.ok) return r6;
  pos = r6.pos;
  if (r6.node != null) {
    if (r6.node.name == "_inline") {
      for (c in r6.node.children) children.push(c);
    } else {
      children.push(r6.node);
    }
  }

  var r7 = parse_Product(pos);
  if (!r7.ok) return r7;
  pos = r7.pos;
  if (r7.node != null) {
    if (r7.node.name == "_inline") {
      for (c in r7.node.children) children.push(c);
    } else {
      children.push(r7.node);
    }
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before1 = pos;
      var r2 = parse_loop3(pos);
      if (!r2.ok) break;
      if (r2.pos == before1) break;
      pos = r2.pos;
      for (c in r2.node.children) children.push(c);
    }
    return success(pos, new PNode("Sum", input.substring(start, pos), start, pos, children));
  }

  function parse_Product(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_Unary(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var parse_loop3 = function(pos:Int):ParseResult {
  var children = [];
  var r4 = parse__(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  if (r4.node != null) {
    if (r4.node.name == "_inline") {
      for (c in r4.node.children) children.push(c);
    } else {
      children.push(r4.node);
    }
  }

  var r5 = parse_MulOp(pos);
  if (!r5.ok) return r5;
  pos = r5.pos;
  if (r5.node != null) {
    if (r5.node.name == "_inline") {
      for (c in r5.node.children) children.push(c);
    } else {
      children.push(r5.node);
    }
  }

  var r6 = parse__(pos);
  if (!r6.ok) return r6;
  pos = r6.pos;
  if (r6.node != null) {
    if (r6.node.name == "_inline") {
      for (c in r6.node.children) children.push(c);
    } else {
      children.push(r6.node);
    }
  }

  var r7 = parse_Unary(pos);
  if (!r7.ok) return r7;
  pos = r7.pos;
  if (r7.node != null) {
    if (r7.node.name == "_inline") {
      for (c in r7.node.children) children.push(c);
    } else {
      children.push(r7.node);
    }
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before1 = pos;
      var r2 = parse_loop3(pos);
      if (!r2.ok) break;
      if (r2.pos == before1) break;
      pos = r2.pos;
      for (c in r2.node.children) children.push(c);
    }
    return success(pos, new PNode("Product", input.substring(start, pos), start, pos, children));
  }

  function parse_Unary(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  var r3 = parse_Neg(pos);
  if (!r3.ok) return r3;
  pos = r3.pos;
  if (r3.node != null) {
    if (r3.node.name == "_inline") {
      for (c in r3.node.children) children.push(c);
    } else {
      children.push(r3.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  var r4 = parse_Power(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  if (r4.node != null) {
    if (r4.node.name == "_inline") {
      for (c in r4.node.children) children.push(c);
    } else {
      children.push(r4.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);
    return success(pos, new PNode("_inline", null, start, pos, children));
  }

  function parse_Neg(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "-") {
      children.push(new PNode("_literal", "-", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"-"');
    }

    var r0 = parse__(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var r1 = parse_Unary(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }
    return success(pos, new PNode("Neg", input.substring(start, pos), start, pos, children));
  }

  function parse_Power(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_Primary(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  var r3 = parse__(pos);
  if (!r3.ok) return r3;
  pos = r3.pos;
  if (r3.node != null) {
    if (r3.node.name == "_inline") {
      for (c in r3.node.children) children.push(c);
    } else {
      children.push(r3.node);
    }
  }

  if (input.substr(pos, 1) == "^") {
    children.push(new PNode("_literal", "^", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"^"');
  }

  var r4 = parse__(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  if (r4.node != null) {
    if (r4.node.name == "_inline") {
      for (c in r4.node.children) children.push(c);
    } else {
      children.push(r4.node);
    }
  }

  var r5 = parse_Unary(pos);
  if (!r5.ok) return r5;
  pos = r5.pos;
  if (r5.node != null) {
    if (r5.node.name == "_inline") {
      for (c in r5.node.children) children.push(c);
    } else {
      children.push(r5.node);
    }
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r1 = parse_opt2(pos);
    if (r1.ok) {
      pos = r1.pos;
      for (c in r1.node.children) children.push(c);
    }
    return success(pos, new PNode("Power", input.substring(start, pos), start, pos, children));
  }

  function parse_Primary(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  var r3 = parse_Number(pos);
  if (!r3.ok) return r3;
  pos = r3.pos;
  if (r3.node != null) {
    if (r3.node.name == "_inline") {
      for (c in r3.node.children) children.push(c);
    } else {
      children.push(r3.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  var r4 = parse_PointCurve(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  if (r4.node != null) {
    if (r4.node.name == "_inline") {
      for (c in r4.node.children) children.push(c);
    } else {
      children.push(r4.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt4 = function(pos:Int):ParseResult {
  var children = [];
  var r5 = parse_Call(pos);
  if (!r5.ok) return r5;
  pos = r5.pos;
  if (r5.node != null) {
    if (r5.node.name == "_inline") {
      for (c in r5.node.children) children.push(c);
    } else {
      children.push(r5.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt4(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt5 = function(pos:Int):ParseResult {
  var children = [];
  var r6 = parse_Name(pos);
  if (!r6.ok) return r6;
  pos = r6.pos;
  if (r6.node != null) {
    if (r6.node.name == "_inline") {
      for (c in r6.node.children) children.push(c);
    } else {
      children.push(r6.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt5(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt6 = function(pos:Int):ParseResult {
  var children = [];
  var r7 = parse_Group(pos);
  if (!r7.ok) return r7;
  pos = r7.pos;
  if (r7.node != null) {
    if (r7.node.name == "_inline") {
      for (c in r7.node.children) children.push(c);
    } else {
      children.push(r7.node);
    }
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt6(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);
    return success(pos, new PNode("_inline", null, start, pos, children));
  }

  function parse_Group(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "(") {
      children.push(new PNode("_literal", "(", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"("');
    }

    var r0 = parse__(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var r1 = parse_Sum(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }

    var r2 = parse__(pos);
    if (!r2.ok) return r2;
    pos = r2.pos;
    if (r2.node != null) {
      if (r2.node.name == "_inline") {
        for (c in r2.node.children) children.push(c);
      } else {
        children.push(r2.node);
      }
    }

    if (input.substr(pos, 1) == ")") {
      children.push(new PNode("_literal", ")", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '")"');
    }
    return success(pos, new PNode("_inline", null, start, pos, children));
  }

  function parse_PointCurve(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_PointFn(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var r1 = parse__(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }

    if (input.substr(pos, 1) == "(") {
      children.push(new PNode("_literal", "(", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"("');
    }

    var r2 = parse__(pos);
    if (!r2.ok) return r2;
    pos = r2.pos;
    if (r2.node != null) {
      if (r2.node.name == "_inline") {
        for (c in r2.node.children) children.push(c);
      } else {
        children.push(r2.node);
      }
    }

    var parse_opt4 = function(pos:Int):ParseResult {
  var children = [];
  var r5 = parse_Open(pos);
  if (!r5.ok) return r5;
  pos = r5.pos;
  if (r5.node != null) {
    if (r5.node.name == "_inline") {
      for (c in r5.node.children) children.push(c);
    } else {
      children.push(r5.node);
    }
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r3 = parse_opt4(pos);
    if (r3.ok) {
      pos = r3.pos;
      for (c in r3.node.children) children.push(c);
    }

    var r5 = parse__(pos);
    if (!r5.ok) return r5;
    pos = r5.pos;
    if (r5.node != null) {
      if (r5.node.name == "_inline") {
        for (c in r5.node.children) children.push(c);
      } else {
        children.push(r5.node);
      }
    }

    var r6 = parse_Point(pos);
    if (!r6.ok) return r6;
    pos = r6.pos;
    if (r6.node != null) {
      if (r6.node.name == "_inline") {
        for (c in r6.node.children) children.push(c);
      } else {
        children.push(r6.node);
      }
    }

    var parse_loop9 = function(pos:Int):ParseResult {
  var children = [];
  var r10 = parse__(pos);
  if (!r10.ok) return r10;
  pos = r10.pos;
  if (r10.node != null) {
    if (r10.node.name == "_inline") {
      for (c in r10.node.children) children.push(c);
    } else {
      children.push(r10.node);
    }
  }

  var parse_opt12 = function(pos:Int):ParseResult {
  var children = [];
  var r13 = parse_Sep(pos);
  if (!r13.ok) return r13;
  pos = r13.pos;
  if (r13.node != null) {
    if (r13.node.name == "_inline") {
      for (c in r13.node.children) children.push(c);
    } else {
      children.push(r13.node);
    }
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
  };
  var r11 = parse_opt12(pos);
  if (r11.ok) {
    pos = r11.pos;
    for (c in r11.node.children) children.push(c);
  }

  var r13 = parse__(pos);
  if (!r13.ok) return r13;
  pos = r13.pos;
  if (r13.node != null) {
    if (r13.node.name == "_inline") {
      for (c in r13.node.children) children.push(c);
    } else {
      children.push(r13.node);
    }
  }

  var r14 = parse_Point(pos);
  if (!r14.ok) return r14;
  pos = r14.pos;
  if (r14.node != null) {
    if (r14.node.name == "_inline") {
      for (c in r14.node.children) children.push(c);
    } else {
      children.push(r14.node);
    }
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before7 = pos;
      var r8 = parse_loop9(pos);
      if (!r8.ok) break;
      if (r8.pos == before7) break;
      pos = r8.pos;
      for (c in r8.node.children) children.push(c);
    }

    var r10 = parse__(pos);
    if (!r10.ok) return r10;
    pos = r10.pos;
    if (r10.node != null) {
      if (r10.node.name == "_inline") {
        for (c in r10.node.children) children.push(c);
      } else {
        children.push(r10.node);
      }
    }

    var parse_opt12 = function(pos:Int):ParseResult {
  var children = [];
  var r13 = parse_Close(pos);
  if (!r13.ok) return r13;
  pos = r13.pos;
  if (r13.node != null) {
    if (r13.node.name == "_inline") {
      for (c in r13.node.children) children.push(c);
    } else {
      children.push(r13.node);
    }
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r11 = parse_opt12(pos);
    if (r11.ok) {
      pos = r11.pos;
      for (c in r11.node.children) children.push(c);
    }

    var r13 = parse__(pos);
    if (!r13.ok) return r13;
    pos = r13.pos;
    if (r13.node != null) {
      if (r13.node.name == "_inline") {
        for (c in r13.node.children) children.push(c);
      } else {
        children.push(r13.node);
      }
    }

    if (input.substr(pos, 1) == ")") {
      children.push(new PNode("_literal", ")", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '")"');
    }
    return success(pos, new PNode("PointCurve", input.substring(start, pos), start, pos, children));
  }

  function parse_PointFn(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 6) == "interp") {
    children.push(new PNode("_literal", "interp", pos, pos + 6, []));
    pos += 6;
  } else {
    return fail(pos, '"interp"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 6) == "smooth") {
    children.push(new PNode("_literal", "smooth", pos, pos + 6, []));
    pos += 6;
  } else {
    return fail(pos, '"smooth"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt4 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 4) == "hold") {
    children.push(new PNode("_literal", "hold", pos, pos + 4, []));
    pos += 4;
  } else {
    return fail(pos, '"hold"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt4(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);
    return success(pos, new PNode("PointFn", input.substring(start, pos), start, pos, []));
  }

  function parse_Point(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "(") {
      children.push(new PNode("_literal", "(", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"("');
    }

    var r0 = parse__(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var r1 = parse_Signed(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }

    var r2 = parse__(pos);
    if (!r2.ok) return r2;
    pos = r2.pos;
    if (r2.node != null) {
      if (r2.node.name == "_inline") {
        for (c in r2.node.children) children.push(c);
      } else {
        children.push(r2.node);
      }
    }

    if (input.substr(pos, 1) == ",") {
      children.push(new PNode("_literal", ",", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '","');
    }

    var r3 = parse__(pos);
    if (!r3.ok) return r3;
    pos = r3.pos;
    if (r3.node != null) {
      if (r3.node.name == "_inline") {
        for (c in r3.node.children) children.push(c);
      } else {
        children.push(r3.node);
      }
    }

    var r4 = parse_Signed(pos);
    if (!r4.ok) return r4;
    pos = r4.pos;
    if (r4.node != null) {
      if (r4.node.name == "_inline") {
        for (c in r4.node.children) children.push(c);
      } else {
        children.push(r4.node);
      }
    }

    var r5 = parse__(pos);
    if (!r5.ok) return r5;
    pos = r5.pos;
    if (r5.node != null) {
      if (r5.node.name == "_inline") {
        for (c in r5.node.children) children.push(c);
      } else {
        children.push(r5.node);
      }
    }

    if (input.substr(pos, 1) == ")") {
      children.push(new PNode("_literal", ")", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '")"');
    }
    return success(pos, new PNode("Point", input.substring(start, pos), start, pos, children));
  }

  function parse_Call(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_Name(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }

    var r1 = parse__(pos);
    if (!r1.ok) return r1;
    pos = r1.pos;
    if (r1.node != null) {
      if (r1.node.name == "_inline") {
        for (c in r1.node.children) children.push(c);
      } else {
        children.push(r1.node);
      }
    }

    if (input.substr(pos, 1) == "(") {
      children.push(new PNode("_literal", "(", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"("');
    }

    var r2 = parse__(pos);
    if (!r2.ok) return r2;
    pos = r2.pos;
    if (r2.node != null) {
      if (r2.node.name == "_inline") {
        for (c in r2.node.children) children.push(c);
      } else {
        children.push(r2.node);
      }
    }

    var r3 = parse_Sum(pos);
    if (!r3.ok) return r3;
    pos = r3.pos;
    if (r3.node != null) {
      if (r3.node.name == "_inline") {
        for (c in r3.node.children) children.push(c);
      } else {
        children.push(r3.node);
      }
    }

    var parse_loop6 = function(pos:Int):ParseResult {
  var children = [];
  var r7 = parse__(pos);
  if (!r7.ok) return r7;
  pos = r7.pos;
  if (r7.node != null) {
    if (r7.node.name == "_inline") {
      for (c in r7.node.children) children.push(c);
    } else {
      children.push(r7.node);
    }
  }

  if (input.substr(pos, 1) == ",") {
    children.push(new PNode("_literal", ",", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '","');
  }

  var r8 = parse__(pos);
  if (!r8.ok) return r8;
  pos = r8.pos;
  if (r8.node != null) {
    if (r8.node.name == "_inline") {
      for (c in r8.node.children) children.push(c);
    } else {
      children.push(r8.node);
    }
  }

  var r9 = parse_Sum(pos);
  if (!r9.ok) return r9;
  pos = r9.pos;
  if (r9.node != null) {
    if (r9.node.name == "_inline") {
      for (c in r9.node.children) children.push(c);
    } else {
      children.push(r9.node);
    }
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before4 = pos;
      var r5 = parse_loop6(pos);
      if (!r5.ok) break;
      if (r5.pos == before4) break;
      pos = r5.pos;
      for (c in r5.node.children) children.push(c);
    }

    var r7 = parse__(pos);
    if (!r7.ok) return r7;
    pos = r7.pos;
    if (r7.node != null) {
      if (r7.node.name == "_inline") {
        for (c in r7.node.children) children.push(c);
      } else {
        children.push(r7.node);
      }
    }

    if (input.substr(pos, 1) == ")") {
      children.push(new PNode("_literal", ")", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '")"');
    }
    return success(pos, new PNode("Call", input.substring(start, pos), start, pos, children));
  }

  function parse_Name(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = ~/^[a-zA-Z_]/;
    if (r0.match(input.substring(pos))) {
      var matched = r0.matched(0);
      var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
      pos += matched.length;
      children.push(node);
    } else {
      return fail(pos, "[a-zA-Z_]");
    }

    var parse_loop3 = function(pos:Int):ParseResult {
  var children = [];
  var r4 = ~/^[a-zA-Z0-9_]/;
  if (r4.match(input.substring(pos))) {
    var matched = r4.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[a-zA-Z0-9_]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before1 = pos;
      var r2 = parse_loop3(pos);
      if (!r2.ok) break;
      if (r2.pos == before1) break;
      pos = r2.pos;
      for (c in r2.node.children) children.push(c);
    }
    return success(pos, new PNode("Name", input.substring(start, pos), start, pos, []));
  }

  function parse_Signed(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var parse_opt1 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "-") {
    children.push(new PNode("_literal", "-", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"-"');
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r0 = parse_opt1(pos);
    if (r0.ok) {
      pos = r0.pos;
      for (c in r0.node.children) children.push(c);
    }

    var r2 = parse_Digits(pos);
    if (!r2.ok) return r2;
    pos = r2.pos;
    if (r2.node != null) {
      if (r2.node.name == "_inline") {
        for (c in r2.node.children) children.push(c);
      } else {
        children.push(r2.node);
      }
    }
    return success(pos, new PNode("Signed", input.substring(start, pos), start, pos, []));
  }

  function parse_Number(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var r0 = parse_Digits(pos);
    if (!r0.ok) return r0;
    pos = r0.pos;
    if (r0.node != null) {
      if (r0.node.name == "_inline") {
        for (c in r0.node.children) children.push(c);
      } else {
        children.push(r0.node);
      }
    }
    return success(pos, new PNode("Number", input.substring(start, pos), start, pos, []));
  }

  function parse_Digits(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  var parse_loop4 = function(pos:Int):ParseResult {
  var children = [];
  var r5 = ~/^[0-9]/;
  if (r5.match(input.substring(pos))) {
    var matched = r5.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[0-9]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
  };
  var r3 = parse_loop4(pos);
  if (!r3.ok) return r3;
  pos = r3.pos;
  for (c in r3.node.children) children.push(c);
  while (true) {
    var before = pos;
    var r2 = parse_loop4(pos);
    if (!r2.ok) break;
    if (r2.pos == before) break;
    pos = r2.pos;
    for (c in r2.node.children) children.push(c);
  }

  var parse_opt6 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == ".") {
    children.push(new PNode("_literal", ".", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"."');
  }

  var parse_loop9 = function(pos:Int):ParseResult {
  var children = [];
  var r10 = ~/^[0-9]/;
  if (r10.match(input.substring(pos))) {
    var matched = r10.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[0-9]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
  };
  while (true) {
    var before7 = pos;
    var r8 = parse_loop9(pos);
    if (!r8.ok) break;
    if (r8.pos == before7) break;
    pos = r8.pos;
    for (c in r8.node.children) children.push(c);
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
  };
  var r5 = parse_opt6(pos);
  if (r5.ok) {
    pos = r5.pos;
    for (c in r5.node.children) children.push(c);
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == ".") {
    children.push(new PNode("_literal", ".", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"."');
  }

  var parse_loop5 = function(pos:Int):ParseResult {
  var children = [];
  var r6 = ~/^[0-9]/;
  if (r6.match(input.substring(pos))) {
    var matched = r6.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[0-9]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
  };
  var r4 = parse_loop5(pos);
  if (!r4.ok) return r4;
  pos = r4.pos;
  for (c in r4.node.children) children.push(c);
  while (true) {
    var before = pos;
    var r2 = parse_loop5(pos);
    if (!r2.ok) break;
    if (r2.pos == before) break;
    pos = r2.pos;
    for (c in r2.node.children) children.push(c);
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);

    var parse_opt5 = function(pos:Int):ParseResult {
  var children = [];
  var r6 = ~/^[eE]/;
  if (r6.match(input.substring(pos))) {
    var matched = r6.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[eE]");
  }

  var parse_opt8 = function(pos:Int):ParseResult {
  var children = [];
  var start9 = pos;
  var choice_res10:ParseResult = null;
  if (choice_res10 == null || !choice_res10.ok) {
    var parse_opt11 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "+") {
    children.push(new PNode("_literal", "+", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"+"');
  }
  return success(pos, new PNode("_choice_option", null, start9, pos, children));
    };
    choice_res10 = parse_opt11(start9);
  }

  if (choice_res10 == null || !choice_res10.ok) {
    var parse_opt12 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "-") {
    children.push(new PNode("_literal", "-", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"-"');
  }
  return success(pos, new PNode("_choice_option", null, start9, pos, children));
    };
    choice_res10 = parse_opt12(start9);
  }
  if (choice_res10 == null || !choice_res10.ok) return choice_res10;
  pos = choice_res10.pos;
  for (c in choice_res10.node.children) children.push(c);
  return success(pos, new PNode("_opt", null, 0, pos, children));
  };
  var r7 = parse_opt8(pos);
  if (r7.ok) {
    pos = r7.pos;
    for (c in r7.node.children) children.push(c);
  }

  var parse_loop10 = function(pos:Int):ParseResult {
  var children = [];
  var r11 = ~/^[0-9]/;
  if (r11.match(input.substring(pos))) {
    var matched = r11.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[0-9]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
  };
  var r9 = parse_loop10(pos);
  if (!r9.ok) return r9;
  pos = r9.pos;
  for (c in r9.node.children) children.push(c);
  while (true) {
    var before = pos;
    var r2 = parse_loop10(pos);
    if (!r2.ok) break;
    if (r2.pos == before) break;
    pos = r2.pos;
    for (c in r2.node.children) children.push(c);
  }
  return success(pos, new PNode("_opt", null, 0, pos, children));
    };
    var r4 = parse_opt5(pos);
    if (r4.ok) {
      pos = r4.pos;
      for (c in r4.node.children) children.push(c);
    }
    return success(pos, new PNode("Digits", input.substring(start, pos), start, pos, children));
  }

  function parse_AddOp(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "+") {
    children.push(new PNode("_literal", "+", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"+"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "-") {
    children.push(new PNode("_literal", "-", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"-"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);
    return success(pos, new PNode("AddOp", input.substring(start, pos), start, pos, []));
  }

  function parse_MulOp(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var start0 = pos;
    var choice_res1:ParseResult = null;
    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt2 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "*") {
    children.push(new PNode("_literal", "*", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"*"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt2(start0);
    }

    if (choice_res1 == null || !choice_res1.ok) {
      var parse_opt3 = function(pos:Int):ParseResult {
  var children = [];
  if (input.substr(pos, 1) == "/") {
    children.push(new PNode("_literal", "/", pos, pos + 1, []));
    pos += 1;
  } else {
    return fail(pos, '"/"');
  }
  return success(pos, new PNode("_choice_option", null, start0, pos, children));
      };
      choice_res1 = parse_opt3(start0);
    }
    if (choice_res1 == null || !choice_res1.ok) return choice_res1;
    pos = choice_res1.pos;
    for (c in choice_res1.node.children) children.push(c);
    return success(pos, new PNode("MulOp", input.substring(start, pos), start, pos, []));
  }

  function parse_Open(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "[") {
      children.push(new PNode("_literal", "[", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"["');
    }
    return success(pos, null);
  }

  function parse_Close(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == "]") {
      children.push(new PNode("_literal", "]", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '"]"');
    }
    return success(pos, null);
  }

  function parse_Sep(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    if (input.substr(pos, 1) == ",") {
      children.push(new PNode("_literal", ",", pos, pos + 1, []));
      pos += 1;
    } else {
      return fail(pos, '","');
    }
    return success(pos, null);
  }

  function parse__(pos:Int):ParseResult {
    var start = pos;
    var children = [];
    var parse_loop2 = function(pos:Int):ParseResult {
  var children = [];
  var r3 = ~/^[ \t\r\n]/;
  if (r3.match(input.substring(pos))) {
    var matched = r3.matched(0);
    var node = new PNode("_charclass", matched, pos, pos + matched.length, []);
    pos += matched.length;
    children.push(node);
  } else {
    return fail(pos, "[ \t\r\n]");
  }
  return success(pos, new PNode("_loop", null, 0, pos, children));
    };
    while (true) {
      var before0 = pos;
      var r1 = parse_loop2(pos);
      if (!r1.ok) break;
      if (r1.pos == before0) break;
      pos = r1.pos;
      for (c in r1.node.children) children.push(c);
    }
    return success(pos, null);
  }
}
