-- PyLang 3: bounded Python-syntax AST interpreter. No Lua code generation or external processes.
-- Values are explicit interpreter objects; program code cannot access GLua globals or entities.
local P=PYWIRE
local VM={}
P.Python=VM
local NONE={tag="none"}
local unpack=unpack or table.unpack
local clock=SysTime or os.clock
local MAX_ITEMS,MAX_STRING=2048,4096
local function problem(line,msg) error({python=true,line=line or 1,message=tostring(msg)},0) end
local function formatError(e)
    if type(e)=="table" and e.python then return "Line "..e.line..": "..e.message end
    return "Interpreter error: "..tostring(e)
end
local function tag(v) return type(v)=="table" and v.tag or type(v) end
local function seq(a,kind) return {tag=kind or "list",items=a or {}} end
local function dict() return {tag="dict",data={},keys={}} end
local function native(f) return {tag="native",fn=f} end
local function put(d,k,v,line)
    if type(k)~="number" and type(k)~="string" and type(k)~="boolean" then problem(line,"Dictionary keys must be strings, numbers or booleans") end
    if d.data[k]==nil then
        if #d.keys>=MAX_ITEMS then problem(line,"Dictionary size limit") end
        d.keys[#d.keys+1]=k
    end
    d.data[k]=v
end
local function removeKey(d,k)
    if d.data[k]==nil then return NONE end
    local v=d.data[k]
    d.data[k]=nil
    for i,key in ipairs(d.keys) do if key==k then table.remove(d.keys,i) break end end
    return v
end
local function bounded(n,line)
    if type(n)~="number" or n~=n or n==math.huge or n==-math.huge or math.abs(n)>1e100 then problem(line,"Expected a finite, bounded number") end
    return n
end
local function number(v,line) if type(v)=="boolean" then return v and 1 or 0 end return bounded(v,line) end
local function clamp(v,a,b,line) return math.max(a,math.min(b,number(v,line))) end
local function truth(v)
    local k=tag(v)
    if v==NONE or v==nil or v==false then return false end
    if k=="number" then return v~=0 end
    if k=="string" then return #v~=0 end
    if k=="list" or k=="tuple" then return #v.items>0 end
    if k=="dict" then return #v.keys>0 end
    return true
end
local function repr(v,depth)
    depth=depth or 0
    if depth>6 then return "..." end
    local k=tag(v)
    if v==NONE or v==nil then return "None" end
    if k=="boolean" then return v and "True" or "False" end
    if k=="number" or k=="string" then return tostring(v) end
    if k=="list" or k=="tuple" then
        local t={} for i,x in ipairs(v.items) do if i>80 then t[#t+1]="..." break end t[#t+1]=repr(x,depth+1) end
        return (k=="tuple" and "(" or "[")..table.concat(t,", ")..(k=="tuple" and ")" or "]")
    end
    if k=="dict" then
        local t={} for i,key in ipairs(v.keys) do if i>80 then t[#t+1]="..." break end t[#t+1]=repr(key,depth+1)..": "..repr(v.data[key],depth+1) end
        return "{"..table.concat(t,", ").."}"
    end
    return "<"..k..">"
end
local function checkedString(s,line) if #s>MAX_STRING then problem(line,"String size limit (4096 bytes)") end return s end

-- Lexer: indentation tokens, brackets across lines, safe strings, numbers and comments.
local function lex(source)
    if type(source)~="string" or #source>24000 then problem(1,"Maximum source size is 24 KB") end
    source=source:gsub("\r\n","\n"):gsub("\r","\n")
    local tokens,indents,brackets={}, {0}, {}
    local lineNo=0
    local function push(k,v,l)
        if #tokens>=12000 then problem(l,"Token limit exceeded") end
        tokens[#tokens+1]={k=k,v=v,line=l}
    end
    local pair={["("]=")",["["]="]",["{"]="}"}
    local escapes={n="\n",r="\r",t="\t",["\\"]="\\",["'"]="'",['"']='"'}
    for line in (source.."\n"):gmatch("([^\n]*)\n") do
        lineNo=lineNo+1
        local i,col=1,0
        while i<=#line do
            local c=line:sub(i,i)
            if c==" " then col=col+1 elseif c=="\t" then col=col+4 else break end
            i=i+1
        end
        if i<=#line and line:sub(i,i)~="#" then
            if #brackets==0 then
                if col>indents[#indents] then
                    if #indents>=32 then problem(lineNo,"Too many nested blocks") end
                    indents[#indents+1]=col push("indent","<indent>",lineNo)
                elseif col<indents[#indents] then
                    while col<indents[#indents] do table.remove(indents) push("dedent","<dedent>",lineNo) end
                    if col~=indents[#indents] then problem(lineNo,"Inconsistent indentation") end
                end
            end
            while i<=#line do
                local c=line:sub(i,i)
                if c==" " or c=="\t" then i=i+1
                elseif c=="#" then break
                elseif c=="'" or c=='"' or ((c=="f" or c=="F") and (line:sub(i+1,i+1)=="'" or line:sub(i+1,i+1)=='"')) then
                    local f=c=="f" or c=="F"
                    if f then i=i+1 c=line:sub(i,i) end
                    local quote=c
                    if line:sub(i,i+2)==quote..quote..quote then problem(lineNo,"Triple-quoted strings are not supported") end
                    i=i+1 local parts={} local done=false
                    while i<=#line do
                        local ch=line:sub(i,i)
                        if ch==quote then i=i+1 done=true break
                        elseif ch=="\\" then
                            i=i+1 local e=line:sub(i,i)
                            parts[#parts+1]=escapes[e] or e i=i+1
                        else parts[#parts+1]=ch i=i+1 end
                    end
                    if not done then problem(lineNo,"Unterminated string") end
                    push(f and "fstr" or "string",checkedString(table.concat(parts),lineNo),lineNo)
                elseif c:match("%d") or (c=="." and line:sub(i+1,i+1):match("%d")) then
                    local rest=line:sub(i)
                    local raw=rest:match("^0[xX][%da-fA-F]+") or rest:match("^%d+%.?%d*[eE][%+%-]?%d+") or rest:match("^%.%d+[eE][%+%-]?%d+") or rest:match("^%d+%.?%d*") or rest:match("^%.%d+")
                    local val=tonumber(raw)
                    if not val then problem(lineNo,"Invalid number") end
                    push("number",bounded(val,lineNo),lineNo) i=i+#raw
                elseif c:match("[%a_]") then
                    local name=line:sub(i):match("^[%a_][%w_]*")
                    if name:sub(1,1)=="_" then problem(lineNo,"Private names are not available") end
                    push("id",name,lineNo) i=i+#name
                else
                    local a,b=line:sub(i,i+2),line:sub(i,i+1)
                    if a=="//=" or a=="**=" then push("op",a,lineNo) i=i+3
                    elseif b=="==" or b=="!=" or b=="<=" or b==">=" or b=="+=" or b=="-=" or b=="*=" or b=="/=" or b=="%=" or b=="//" or b=="**" then push("op",b,lineNo) i=i+2
                    elseif c:find("[+%-%*/%%<>=:,.();%[%]{}]") then
                        if pair[c] then
                            brackets[#brackets+1]=pair[c]
                            if #brackets>48 then problem(lineNo,"Expression nesting limit") end
                        elseif c==")" or c=="]" or c=="}" then
                            if brackets[#brackets]~=c then problem(lineNo,"Mismatched bracket") end
                            table.remove(brackets)
                        end
                        push("op",c,lineNo) i=i+1
                    else problem(lineNo,"Unsupported character: "..c) end
                end
            end
            if #brackets==0 then push("nl","<nl>",lineNo) end
        end
    end
    if #brackets>0 then problem(lineNo,"Unclosed bracket") end
    while #indents>1 do table.remove(indents) push("dedent","<dedent>",lineNo) end
    push("eof","<eof>",lineNo)
    return tokens
end

-- Parser. Builds a closed AST; it never emits or evaluates Lua source.
local Parser={}
Parser.__index=Parser
function Parser.new(tokens) return setmetatable({tokens=tokens,i=1,nodes=0,depth=0},Parser) end
function Parser:peek(offset) return self.tokens[self.i+(offset or 0)] or self.tokens[#self.tokens] end
function Parser:is(v) return self:peek().v==v end
function Parser:take() local t=self:peek() self.i=self.i+1 return t end
function Parser:accept(v) if self:is(v) then return self:take() end end
function Parser:expect(v) local t=self:take() if t.v~=v then problem(t.line,"Expected '"..v.."', got '"..tostring(t.v).."'") end return t end
function Parser:identifier() local t=self:take() if t.k~="id" then problem(t.line,"Expected identifier") end return t end
function Parser:node(k,t,fields)
    self.nodes=self.nodes+1 if self.nodes>4500 then problem(t.line,"Program AST limit") end
    fields=fields or {} fields.k=k fields.line=t.line return fields
end
local prec={["or"]=1,["and"]=2,["=="]=4,["!="]=4,["<"]=4,[">"]=4,["<="]=4,[">="]=4,["in"]=4,["not in"]=4,["is"]=4,["is not"]=4,["+"]=5,["-"]=5,["*"]=6,["/"]=6,["//"]=6,["%"]=6,["**"]=8}
local function operator(p)
    local a=p:peek().v local b=p:peek(1).v
    if a=="not" and b=="in" then return "not in",2 end
    if a=="is" and b=="not" then return "is not",2 end
    return a,1
end
function Parser:fstring(t)
    local s=t.v local parts={} local index=1 local text={}
    local function flush() if #text>0 then parts[#parts+1]={text=table.concat(text)} text={} end end
    while index<=#s do
        local c=s:sub(index,index) local nextc=s:sub(index+1,index+1)
        if c=="{" and nextc=="{" then text[#text+1]="{" index=index+2
        elseif c=="}" and nextc=="}" then text[#text+1]="}" index=index+2
        elseif c=="{" then
            flush()
            local j=index+1 local depth=0 local q=nil local colon=nil
            while j<=#s do
                local d=s:sub(j,j)
                if q then if d=="\\" then j=j+1 elseif d==q then q=nil end
                elseif d=="'" or d=='"' then q=d
                elseif d=="(" or d=="[" or d=="{" then depth=depth+1
                elseif d==")" or d=="]" then depth=depth-1
                elseif d=="}" then if depth==0 then break else depth=depth-1 end
                elseif d==":" and depth==0 and not colon then colon=j end
                j=j+1
            end
            if j>#s then problem(t.line,"Unclosed f-string expression") end
            local expression=s:sub(index+1,(colon or j)-1):match("^%s*(.-)%s*$")
            if #expression==0 or #expression>512 then problem(t.line,"Invalid f-string expression") end
            local sub=Parser.new(lex(expression))
            local expr=sub:expr(0)
            if not sub:is("<nl>") and not sub:is("<eof>") then problem(t.line,"Invalid f-string expression") end
            self.nodes=self.nodes+sub.nodes
            parts[#parts+1]={expr=expr,format=colon and s:sub(colon+1,j-1) or nil}
            index=j+1
        elseif c=="}" then problem(t.line,"Unmatched f-string brace")
        else text[#text+1]=c index=index+1 end
    end
    flush()
    return self:node("fstr",t,{parts=parts})
end
function Parser:atom()
    local t=self:take() local v=t.v
    if t.k=="number" or t.k=="string" then return self:node("literal",t,{value=v}) end
    if t.k=="fstr" then return self:fstring(t) end
    if v=="True" or v=="False" or v=="None" then
        local val=NONE if v=="True" then val=true elseif v=="False" then val=false end
        return self:node("literal",t,{value=val})
    end
    if t.k=="id" and v~="not" and v~="if" and v~="else" and v~="for" and v~="in" then return self:node("name",t,{name=v}) end
    if v=="(" then
        if self:accept(")") then return self:node("tuple",t,{items={}}) end
        local first=self:expr(0)
        if not self:accept(",") then self:expect(")") return first end
        local items={first}
        while not self:is(")") do items[#items+1]=self:expr(0) if not self:accept(",") then break end end
        self:expect(")") return self:node("tuple",t,{items=items})
    end
    if v=="[" then
        if self:accept("]") then return self:node("list",t,{items={}}) end
        local first=self:expr(0)
        if self:accept("for") then
            local target=self:loopTarget()
            self:expect("in") local iter=self:expr(0,true)
            local filter=nil if self:accept("if") then filter=self:expr(0,true) end
            self:expect("]") return self:node("comprehension",t,{value=first,target=target,iter=iter,filter=filter})
        end
        local items={first}
        while self:accept(",") and not self:is("]") do items[#items+1]=self:expr(0) end
        self:expect("]") return self:node("list",t,{items=items})
    end
    if v=="{" then
        local pairs={}
        while not self:is("}") do
            local key=self:expr(0) self:expect(":") local val=self:expr(0)
            pairs[#pairs+1]={key=key,value=val}
            if not self:accept(",") then break end
        end
        self:expect("}") return self:node("dict",t,{pairs=pairs})
    end
    problem(t.line,"Expected expression, got '"..tostring(v).."'")
end
function Parser:expr(min,noConditional)
    min=min or 0
    self.depth=self.depth+1 if self.depth>80 then problem(self:peek().line,"Expression depth limit") end
    local t=self:peek() local left
    if t.v=="+" or t.v=="-" or t.v=="not" then
        self:take() left=self:node("unary",t,{op=t.v,value=self:expr(t.v=="not" and 3 or 7,true)})
    else left=self:atom() end
    while true do
        local q=self:peek()
        if q.v=="." then
            self:take() local name=self:identifier()
            left=self:node("attr",q,{object=left,name=name.v})
        elseif q.v=="[" then
            self:take() local key=self:expr(0) self:expect("]")
            left=self:node("index",q,{object=left,key=key})
        elseif q.v=="(" then
            self:take() local args,kwargs={},{} local seenKeyword=false
            while not self:is(")") do
                if self:peek().k=="id" and self:peek(1).v=="=" then
                    seenKeyword=true local k=self:take().v self:take()
                    if kwargs[k] then problem(q.line,"Duplicate keyword argument") end
                    kwargs[k]=self:expr(0)
                else
                    if seenKeyword then problem(q.line,"Positional argument after keyword") end
                    args[#args+1]=self:expr(0)
                end
                if not self:accept(",") then break end
            end
            self:expect(")") left=self:node("call",q,{fn=left,args=args,kwargs=kwargs})
        else break end
    end
    while true do
        local op,n=operator(self) local priority=prec[op]
        if not priority or priority<min then break end
        local tok=self:peek() for _=1,n do self:take() end
        local rhs=self:expr(priority+(op=="**" and 0 or 1),true)
        if priority==4 then
            local args={{op=op,value=rhs}}
            while true do
                local nextop,count=operator(self)
                if prec[nextop]~=4 then break end
                for _=1,count do self:take() end
                args[#args+1]={op=nextop,value=self:expr(5,true)}
            end
            left=self:node("compare",tok,{left=left,comparisons=args})
        else left=self:node("binary",tok,{op=op,left=left,right=rhs}) end
    end
    if min==0 and not noConditional and self:accept("if") then
        local test=self:expr(0,true) self:expect("else")
        left=self:node("condition",t,{yes=left,test=test,no=self:expr(0)})
    end
    self.depth=self.depth-1 return left
end
function Parser:exprList()
    local first=self:expr(0)
    if not self:accept(",") then return first end
    local a={first}
    while not self:is("<nl>") and not self:is("=") and not self:is(";") and not self:is("<eof>") and not self:is(":") do
        a[#a+1]=self:expr(0) if not self:accept(",") then break end
    end
    return self:node("tuple",first,{items=a})
end
function Parser:loopTarget()
    local t=self:identifier() local first=self:node("name",t,{name=t.v})
    if not self:accept(",") then return first end
    local a={first}
    repeat local id=self:identifier() a[#a+1]=self:node("name",id,{name=id.v}) until not self:accept(",")
    return self:node("tuple",t,{items=a})
end
local aug={["+="]="+",["-="]="-",["*="]="*",["/="]="/",["//="]="//",["%="]="%",["**="]="**"}
function Parser:lineEnd() return self:is("<nl>") or self:is("<eof>") or self:is("<dedent>") or self:is(";") end
function Parser:simple()
    local t=self:peek() local v=t.v
    if v=="pass" or v=="break" or v=="continue" then self:take() return self:node(v,t) end
    if v=="return" then self:take() return self:node("return",t,{value=not self:lineEnd() and self:exprList() or nil}) end
    if v=="import" then self:take() self:expect("math") if self:accept("as") then self:expect("math") end return self:node("import",t) end
    if v=="from" then
        self:take() self:expect("math") self:expect("import") local names={}
        repeat local n=self:identifier().v local a=n if self:accept("as") then a=self:identifier().v end names[#names+1]={name=n,alias=a} until not self:accept(",")
        return self:node("importfrom",t,{names=names})
    end
    local x=self:exprList() local op=self:peek().v
    if op=="=" or aug[op] then
        self:take()
        return self:node("assign",t,{target=x,op=aug[op],value=self:exprList()})
    end
    return self:node("expression",t,{value=x})
end
function Parser:suite()
    self:expect(":")
    if self:accept("<nl>") then self:expect("<indent>") local b=self:block(true) self:expect("<dedent>") return b end
    local b={self:simple()}
    while self:accept(";") and not self:lineEnd() do b[#b+1]=self:simple() end
    if not self:accept("<nl>") and not self:is("<eof>") then problem(self:peek().line,"Expected end of statement") end
    return b
end
function Parser:statement()
    local t=self:peek() local v=t.v
    if v=="def" then
        self:take() local name=self:identifier().v self:expect("(") local params={}
        while not self:is(")") do
            local n=self:identifier().v local d=nil if self:accept("=") then d=self:expr(0) end
            params[#params+1]={name=n,default=d} if #params>24 then problem(t.line,"Too many function arguments") end
            if not self:accept(",") then break end
        end
        self:expect(")") return self:node("def",t,{name=name,params=params,body=self:suite()})
    elseif v=="if" then
        self:take() local arms={{test=self:expr(0),body=self:suite()}}
        while self:accept("elif") do arms[#arms+1]={test=self:expr(0),body=self:suite()} end
        local otherwise=nil if self:accept("else") then otherwise=self:suite() end
        return self:node("if",t,{arms=arms,otherwise=otherwise})
    elseif v=="while" then self:take() return self:node("while",t,{test=self:expr(0),body=self:suite()})
    elseif v=="for" then
        self:take() local target=self:loopTarget() self:expect("in")
        return self:node("for",t,{target=target,iter=self:expr(0),body=self:suite()})
    end
    local a={self:simple()}
    while self:accept(";") and not self:lineEnd() do a[#a+1]=self:simple() end
    if not self:accept("<nl>") and not self:is("<eof>") and not self:is("<dedent>") then problem(self:peek().line,"Unexpected '"..tostring(self:peek().v).."'") end
    return self:node("sequence",t,{body=a})
end
function Parser:block(nested)
    local a={}
    while not self:is("<eof>") and not self:is("<dedent>") do
        if self:accept("<nl>") then else a[#a+1]=self:statement() end
    end
    if not nested and not self:is("<eof>") then problem(self:peek().line,"Unexpected dedent") end
    return a
end
function VM.Compile(source)
    local ok,result=pcall(function() local p=Parser.new(lex(source)) return p:block(false) end)
    if not ok then return nil,formatError(result) end
    return result
end

-- AST evaluator and interpreter objects.
local RT={}
RT.__index=RT
local function env(parent) return {values={},parent=parent} end
local function get(e,name,line)
    while e do if e.values[name]~=nil then return e.values[name] end e=e.parent end
    problem(line,"NameError: "..name)
end
function RT:charge(n,line)
    self.budget=self.budget-(n or 1)
    self.line=line or self.line or 1
    if self.budget<0 then problem(self.line,"Instruction limit exceeded") end
    self.check=self.check+1
    if self.check%64==0 and clock()>self.deadline then problem(self.line,"Execution time limit exceeded") end
end
function RT:iter(v,line)
    local k=tag(v)
    if k=="list" or k=="tuple" then return v.items end
    if k=="dict" then return v.keys end
    if k=="string" then
        if #v>MAX_ITEMS then problem(line,"Iteration size limit") end
        local a={} for i=1,#v do a[i]=v:sub(i,i) end return a
    end
    problem(line,"Object is not iterable")
end
local function pyIndex(i,n,line)
    i=number(i,line) if i%1~=0 then problem(line,"Index must be an integer") end
    if i<0 then i=n+i end
    if i<0 or i>=n then problem(line,"IndexError: index out of range") end
    return i+1
end
function RT:index(v,key,line)
    local k=tag(v)
    if k=="dict" then if v.data[key]==nil then problem(line,"KeyError: "..repr(key)) end return v.data[key] end
    if k=="list" or k=="tuple" then return v.items[pyIndex(key,#v.items,line)] end
    if k=="string" then local i=pyIndex(key,#v,line) return v:sub(i,i) end
    problem(line,"Object is not subscriptable")
end
function RT:assign(target,value,e)
    self:charge(1,target.line)
    if target.k=="name" then e.values[target.name]=value
    elseif target.k=="index" then
        local obj=self:eval(target.object,e) local key=self:eval(target.key,e)
        if tag(obj)=="dict" then put(obj,key,value,target.line)
        elseif tag(obj)=="list" then obj.items[pyIndex(key,#obj.items,target.line)]=value
        else problem(target.line,"Item assignment requires list or dictionary") end
    elseif target.k=="tuple" or target.k=="list" then
        local a=self:iter(value,target.line)
        if #a~=#target.items then problem(target.line,"Unpacking size mismatch") end
        for i,t in ipairs(target.items) do self:assign(t,a[i],e) end
    else problem(target.line,"Invalid assignment target") end
end
local function equality(a,b,depth)
    if a==b then return true end
    if depth>8 or tag(a)~=tag(b) then return false end
    local k=tag(a)
    if k=="list" or k=="tuple" then
        if #a.items~=#b.items then return false end
        for i,x in ipairs(a.items) do if not equality(x,b.items[i],depth+1) then return false end end return true
    elseif k=="dict" then
        if #a.keys~=#b.keys then return false end
        for _,key in ipairs(a.keys) do if b.data[key]==nil or not equality(a.data[key],b.data[key],depth+1) then return false end end return true
    end
    return false
end
function RT:compare(op,a,b,line)
    if op=="==" or op=="!=" then local r=equality(a,b,0) if op=="!=" then return not r end return r end
    if op=="is" or op=="is not" then local r=a==b if op=="is not" then return not r end return r end
    if op=="in" or op=="not in" then
        local found=false
        if tag(b)=="dict" then found=b.data[a]~=nil
        elseif type(a)=="string" and type(b)=="string" then found=b:find(a,1,true)~=nil
        else for _,v in ipairs(self:iter(b,line)) do self:charge(1,line) if equality(a,v,0) then found=true break end end end
        if op=="not in" then return not found end return found
    end
    if type(a)~=type(b) or (type(a)~="number" and type(a)~="string") then problem(line,"Unsupported comparison") end
    if op=="<" then return a<b elseif op==">" then return a>b elseif op=="<=" then return a<=b elseif op==">=" then return a>=b end
end
function RT:bin(op,a,b,line)
    local ka,kb=tag(a),tag(b)
    if op=="+" and ka=="string" and kb=="string" then return checkedString(a..b,line) end
    if op=="+" and (ka=="list" or ka=="tuple") and ka==kb then
        if #a.items+#b.items>MAX_ITEMS then problem(line,"Sequence size limit") end
        local out={} for _,v in ipairs(a.items) do out[#out+1]=v end for _,v in ipairs(b.items) do out[#out+1]=v end
        self:charge(#out,line) return seq(out,ka)
    end
    if op=="*" and ((ka=="string" or ka=="list" or ka=="tuple") and kb=="number" or (kb=="string" or kb=="list" or kb=="tuple") and ka=="number") then
        local v,n=a,b if ka=="number" then v,n=b,a end
        if n%1~=0 then problem(line,"Repetition requires integer") end n=math.max(0,n)
        if type(v)=="string" then if n*#v>MAX_STRING or n>MAX_STRING then problem(line,"String size limit") end return string.rep(v,n) end
        if n*#v.items>MAX_ITEMS or n>MAX_ITEMS then problem(line,"Sequence size limit") end
        local out={} for _=1,n do for _,x in ipairs(v.items) do out[#out+1]=x end end self:charge(#out,line) return seq(out,tag(v))
    end
    a,b=number(a,line),number(b,line)
    if op=="+" then return bounded(a+b,line) elseif op=="-" then return bounded(a-b,line)
    elseif op=="*" then return bounded(a*b,line)
    elseif op=="/" or op=="//" or op=="%" then
        if b==0 then problem(line,"ZeroDivisionError") end
        if op=="/" then return bounded(a/b,line) elseif op=="//" then return bounded(math.floor(a/b),line) else return bounded(a-math.floor(a/b)*b,line) end
    elseif op=="**" then if math.abs(b)>1024 then problem(line,"Exponent limit") end return bounded(a^b,line) end
    problem(line,"Unsupported operator "..op)
end
local function binding(names,defaults,fn)
    return native(function(rt,args,kwargs,line)
        if #args>#names then problem(line,"Too many positional arguments") end
        local vals={}
        for i,n in ipairs(names) do
            local value=args[i]
            if kwargs[n]~=nil then if value~=nil then problem(line,"Multiple values for "..n) end value=kwargs[n] end
            if value==nil then value=defaults and defaults[i] end
            if value==nil then problem(line,"Missing argument: "..n) end
            vals[i]=value
        end
        for n in pairs(kwargs) do local found=false for _,valid in ipairs(names) do if n==valid then found=true break end end if not found then problem(line,"Unknown keyword: "..n) end end
        return fn(rt,vals,line)
    end)
end
local function simpleNative(fn)
    return native(function(rt,args,kwargs,line)
        if next(kwargs) then problem(line,"Keyword arguments not supported here") end
        return fn(rt,args,line)
    end)
end
function RT:attribute(v,name,line)
    if name:sub(1,1)=="_" then problem(line,"Private attributes are not available") end
    local k=tag(v)
    if k=="object" then local item=v.fields[name] if item==nil then problem(line,"AttributeError: "..name) end return item end
    if k=="dict" then
        if name=="get" then return binding({"key","default"},{[2]=NONE},function(_,a) local val=v.data[a[1]] return val==nil and a[2] or val end)
        elseif name=="setdefault" then return binding({"key","default"},{[2]=NONE},function(_,a,l) if v.data[a[1]]==nil then put(v,a[1],a[2],l) end return v.data[a[1]] end)
        elseif name=="keys" or name=="values" or name=="items" then return simpleNative(function(rt,a,l)
            if #a~=0 then problem(l,"No arguments expected") end local out={}
            for _,key in ipairs(v.keys) do rt:charge(1,l) out[#out+1]=name=="keys" and key or (name=="values" and v.data[key] or seq({key,v.data[key]},"tuple")) end return seq(out)
        end)
        elseif name=="pop" then return binding({"key"},nil,function(_,a,l) if v.data[a[1]]==nil then problem(l,"KeyError") end return removeKey(v,a[1]) end)
        elseif name=="clear" then return simpleNative(function() v.data={} v.keys={} return NONE end)
        elseif name=="copy" then return simpleNative(function(rt,_,l) local d=dict() for _,key in ipairs(v.keys) do rt:charge(1,l) put(d,key,v.data[key],l) end return d end)
        elseif name=="update" then return binding({"other"},nil,function(rt,a,l) if tag(a[1])~="dict" then problem(l,"Expected dictionary") end for _,key in ipairs(a[1].keys) do rt:charge(1,l) put(v,key,a[1].data[key],l) end return NONE end) end
    elseif k=="list" or k=="tuple" then
        if name=="append" and k=="list" then return binding({"value"},nil,function(_,a,l) if #v.items>=MAX_ITEMS then problem(l,"List size limit") end v.items[#v.items+1]=a[1] return NONE end)
        elseif name=="extend" and k=="list" then return binding({"values"},nil,function(rt,a,l) local list=rt:iter(a[1],l) if #list+#v.items>MAX_ITEMS then problem(l,"List size limit") end for _,x in ipairs(list) do rt:charge(1,l) v.items[#v.items+1]=x end return NONE end)
        elseif name=="pop" and k=="list" then return binding({"index"},{[1]=-1},function(_,a,l) return table.remove(v.items,pyIndex(a[1],#v.items,l)) end)
        elseif name=="clear" and k=="list" then return simpleNative(function() v.items={} return NONE end)
        elseif name=="copy" and k=="list" then return simpleNative(function(rt,_,l) local a={} for _,x in ipairs(v.items) do rt:charge(1,l) a[#a+1]=x end return seq(a) end)
        elseif name=="count" or name=="index" then return binding({"value"},nil,function(rt,a,l)
            local count=0 for i,x in ipairs(v.items) do rt:charge(1,l) if equality(x,a[1],0) then if name=="index" then return i-1 end count=count+1 end end
            if name=="index" then problem(l,"ValueError: item not found") end return count
        end) end
    elseif k=="string" then
        if name=="lower" or name=="upper" or name=="strip" then return simpleNative(function() if name=="lower" then return v:lower() elseif name=="upper" then return v:upper() else return v:match("^%s*(.-)%s*$") end end)
        elseif name=="startswith" or name=="endswith" or name=="find" then return binding({"text"},nil,function(_,a,l)
            if type(a[1])~="string" then problem(l,"Expected string") end
            if name=="startswith" then return v:sub(1,#a[1])==a[1] elseif name=="endswith" then return a[1]=="" or v:sub(-#a[1])==a[1] else local i=v:find(a[1],1,true) return i and i-1 or -1 end
        end)
        elseif name=="split" then return binding({"sep"},{[1]=NONE},function(rt,a,l)
            local out={} if a[1]==NONE then for s in v:gmatch("%S+") do out[#out+1]=s rt:charge(1,l) end
            else if type(a[1])~="string" or a[1]=="" then problem(l,"Invalid split separator") end local from=1 while true do
                local i,j=v:find(a[1],from,true) if not i then out[#out+1]=v:sub(from) break end out[#out+1]=v:sub(from,i-1) from=j+1 rt:charge(1,l)
                if #out>=MAX_ITEMS then problem(l,"Split size limit") end
            end end return seq(out)
        end)
        elseif name=="join" then return binding({"items"},nil,function(rt,a,l)
            local out,bytes={},0 for _,x in ipairs(rt:iter(a[1],l)) do if type(x)~="string" then problem(l,"join expects strings") end bytes=bytes+#x+#v if bytes>MAX_STRING then problem(l,"String size limit") end out[#out+1]=x end return table.concat(out,v)
        end)
        elseif name=="replace" then return binding({"old","new"},nil,function(rt,a,l)
            if type(a[1])~="string" or type(a[2])~="string" or a[1]=="" then problem(l,"Invalid replace arguments") end
            local out,from,total={},1,0 while true do local i,j=v:find(a[1],from,true)
                if not i then out[#out+1]=v:sub(from) break end
                local s=v:sub(from,i-1)..a[2] total=total+#s if total>MAX_STRING then problem(l,"String size limit") end out[#out+1]=s from=j+1 rt:charge(1,l)
            end return checkedString(table.concat(out),l)
        end) end
    end
    problem(line,"AttributeError: "..name)
end
function RT:call(fn,args,kwargs,line)
    self:charge(2,line)
    if tag(fn)=="native" then local result=fn.fn(self,args,kwargs,line) if result==nil then return NONE end return result end
    if tag(fn)~="function" then problem(line,"Object is not callable") end
    self.calls=self.calls+1 if self.calls>24 then problem(line,"Function recursion limit") end
    local e=env(fn.env)
    if #args>#fn.params then problem(line,"Too many arguments") end
    local used={}
    for i,p in ipairs(fn.params) do
        local v=args[i]
        if kwargs[p.name]~=nil then if v~=nil then problem(line,"Duplicate argument") end v=kwargs[p.name] used[p.name]=true end
        if v==nil then v=p.default end
        if v==nil then problem(line,"Missing argument "..p.name) end e.values[p.name]=v
    end
    for key in pairs(kwargs) do if not used[key] then problem(line,"Unknown keyword "..key) end end
    local signal,value=self:block(fn.body,e)
    self.calls=self.calls-1
    if signal=="break" or signal=="continue" then problem(line,"Loop control outside loop") end
    return value==nil and NONE or value
end
function RT:eval(n,e)
    self:charge(1,n.line)
    local k=n.k
    if k=="literal" then return n.value elseif k=="name" then return get(e,n.name,n.line)
    elseif k=="tuple" or k=="list" then local a={} for i,x in ipairs(n.items) do a[i]=self:eval(x,e) end if #a>MAX_ITEMS then problem(n.line,"Sequence limit") end return seq(a,k)
    elseif k=="dict" then local d=dict() for _,p in ipairs(n.pairs) do put(d,self:eval(p.key,e),self:eval(p.value,e),n.line) end return d
    elseif k=="index" then return self:index(self:eval(n.object,e),self:eval(n.key,e),n.line)
    elseif k=="attr" then return self:attribute(self:eval(n.object,e),n.name,n.line)
    elseif k=="call" then
        local fn=self:eval(n.fn,e) local args,kwargs={},{}
        for i,x in ipairs(n.args) do args[i]=self:eval(x,e) end for key,x in pairs(n.kwargs) do kwargs[key]=self:eval(x,e) end
        return self:call(fn,args,kwargs,n.line)
    elseif k=="unary" then local v=self:eval(n.value,e) if n.op=="not" then return not truth(v) elseif n.op=="-" then return -number(v,n.line) else return number(v,n.line) end
    elseif k=="binary" then
        local a=self:eval(n.left,e)
        if n.op=="and" then if truth(a) then return self:eval(n.right,e) end return a
        elseif n.op=="or" then if not truth(a) then return self:eval(n.right,e) end return a end
        return self:bin(n.op,a,self:eval(n.right,e),n.line)
    elseif k=="compare" then
        local a=self:eval(n.left,e) for _,item in ipairs(n.comparisons) do
            local b=self:eval(item.value,e) if not self:compare(item.op,a,b,n.line) then return false end a=b
        end return true
    elseif k=="condition" then if truth(self:eval(n.test,e)) then return self:eval(n.yes,e) else return self:eval(n.no,e) end
    elseif k=="comprehension" then
        local a={} local localenv=env(e)
        for _,item in ipairs(self:iter(self:eval(n.iter,e),n.line)) do self:charge(1,n.line) self:assign(n.target,item,localenv)
            if not n.filter or truth(self:eval(n.filter,localenv)) then a[#a+1]=self:eval(n.value,localenv) end
        end return seq(a)
    elseif k=="fstr" then
        local a={} for _,p in ipairs(n.parts) do
            if p.text then a[#a+1]=p.text else
                local value=self:eval(p.expr,e)
                if p.format then
                    local dp=p.format:match("^%.(%d+)f$")
                    local pad=p.format:match("^0?(%d*)d$")
                    if dp and tonumber(dp)<=8 then a[#a+1]=string.format("%."..dp.."f",number(value,n.line))
                    elseif pad and #pad<=2 and (tonumber(pad) or 0)<=20 then a[#a+1]=string.format("%"..p.format,math.floor(number(value,n.line)))
                    else problem(n.line,"Unsupported f-string format: "..p.format) end
                else a[#a+1]=repr(value) end
            end
        end return checkedString(table.concat(a),n.line)
    end
    problem(n.line,"Unknown expression")
end
function RT:block(body,e)
    for _,n in ipairs(body) do
        self:charge(1,n.line)
        local k=n.k local signal,value
        if k=="sequence" then signal,value=self:block(n.body,e)
        elseif k=="assign" then
            local v=self:eval(n.value,e)
            if n.op then v=self:bin(n.op,self:eval(n.target,e),v,n.line) end
            self:assign(n.target,v,e)
        elseif k=="expression" then self:eval(n.value,e)
        elseif k=="def" then
            local params={} local seen={}
            for _,p in ipairs(n.params) do
                if seen[p.name] then problem(n.line,"Duplicate function parameter") end seen[p.name]=true
                params[#params+1]={name=p.name,default=p.default and self:eval(p.default,e) or nil}
            end
            e.values[n.name]={tag="function",body=n.body,params=params,env=e}
        elseif k=="if" then
            local found=false for _,arm in ipairs(n.arms) do if truth(self:eval(arm.test,e)) then found=true signal,value=self:block(arm.body,e) break end end
            if not found and n.otherwise then signal,value=self:block(n.otherwise,e) end
        elseif k=="for" or k=="while" then
            if k=="for" then
                for _,item in ipairs(self:iter(self:eval(n.iter,e),n.line)) do
                    self:charge(1,n.line) self:assign(n.target,item,e) signal,value=self:block(n.body,e)
                    if signal=="return" then break elseif signal=="break" then signal=nil break else signal=nil end
                end
            else
                while truth(self:eval(n.test,e)) do
                    self:charge(1,n.line) signal,value=self:block(n.body,e)
                    if signal=="return" then break elseif signal=="break" then signal=nil break else signal=nil end
                end
            end
        elseif k=="return" then return "return",n.value and self:eval(n.value,e) or NONE
        elseif k=="break" or k=="continue" then return k
        elseif k=="import" then e.values.math=self.math
        elseif k=="importfrom" then for _,item in ipairs(n.names) do e.values[item.alias]=self:attribute(self.math,item.name,n.line) end
        elseif k~="pass" then problem(n.line,"Unsupported statement: "..k) end
        if signal then return signal,value end
    end
end

-- Conversion is limited to interpreter primitives; no engine objects cross this boundary.
local function fromLua(v,depth,asTuple)
    depth=depth or 0 if depth>12 then return NONE end
    if v==nil then return NONE elseif type(v)~="table" then return v end
    local n=#v local isArray=n>0
    for k in pairs(v) do if type(k)~="number" or k%1~=0 or k<1 or k>n then isArray=false break end end
    if isArray or asTuple then local a={} for i=1,math.min(n,MAX_ITEMS) do a[i]=fromLua(v[i],depth+1) end return seq(a,asTuple and "tuple" or "list") end
    local d=dict() for k,x in pairs(v) do if type(k)=="string" or type(k)=="number" then put(d,k,fromLua(x,depth+1),1) end end return d
end
local function clone(v,seen,depth,count)
    if v==NONE or type(v)~="table" then return v end
    depth=depth or 0 if depth>12 then problem(1,"State nesting limit") end
    seen=seen or {} count=count or {n=0}
    if seen[v] then problem(1,"State cannot contain cyclic references") end seen[v]=true count.n=count.n+1
    if count.n>2500 then problem(1,"State data limit") end
    local k=tag(v) local out
    if k=="dict" then
        out=dict() for _,key in ipairs(v.keys) do if type(key)~="string" then problem(1,"State dictionary keys must be strings") end put(out,key,clone(v.data[key],seen,depth+1,count),1) end
    elseif k=="list" or k=="tuple" then out=seq({},k) for i,x in ipairs(v.items) do out.items[i]=clone(x,seen,depth+1,count) end
    else problem(1,"State cannot contain functions or engine capabilities") end
    seen[v]=nil return out
end
local function quote(s)
    return '"'..s:gsub('[%z\1-\31\\"]',function(c)
        if c=='"' then return '\\"' elseif c=="\\" then return "\\\\" end
        return string.format("\\u%04x",c:byte())
    end)..'"'
end
local function json(v,depth)
    depth=depth or 0 if depth>12 then problem(1,"State nesting limit") end
    local k=tag(v)
    if v==NONE then return "null" elseif k=="boolean" or k=="number" then return tostring(v) elseif k=="string" then return quote(v) end
    local a={}
    if k=="list" or k=="tuple" then for i,x in ipairs(v.items) do a[i]=json(x,depth+1) end return "["..table.concat(a,",").."]"
    elseif k=="dict" then for _,key in ipairs(v.keys) do a[#a+1]=quote(key)..":"..json(v.data[key],depth+1) end return "{"..table.concat(a,",").."}" end
    problem(1,"State value is not serializable")
end
local function triple(rt,v,lo,hi,line)
    local a=rt:iter(v,line) if #a~=3 then problem(line,"Expected 3 values") end
    return {clamp(a[1],lo,hi,line),clamp(a[2],lo,hi,line),clamp(a[3],lo,hi,line)}
end
local function rgba(rt,v,line)
    local a=rt:iter(v,line) if #a~=3 and #a~=4 then problem(line,"Color needs RGB or RGBA") end
    return {clamp(a[1],0,255,line),clamp(a[2],0,255,line),clamp(a[3],0,255,line),a[4]==nil and 255 or clamp(a[4],0,255,line)}
end
local function model(v,line) if type(v)~="string" or #v>120 then problem(line,"Invalid model") end return v end
local function alias(v,line) if type(v)~="string" or #v>24 or not v:match("^[%a][%w_]*$") then problem(line,"Invalid entity/port name") end return v end
local function id(v,line) v=number(v,line) if v%1~=0 or v<1 or v>64 then problem(line,"Object ID must be 1-64") end return v end
local reserved={a=true,b=true,c=true,d=true,run=true,stop=true,reset=true,target=true,egp=true,running=true,error=true,tick=true,entity=true,wirelink=true}
local function portNames(rt,v,line)
    local a=rt:iter(v,line) if #a>8 then problem(line,"Maximum 8 extra ports") end local out,seen={},{}
    for _,n in ipairs(a) do n=alias(n,line) if reserved[n:lower()] or seen[n:lower()] then problem(line,"Reserved/duplicate port "..n) end seen[n:lower()]=true out[#out+1]=n end return out
end

function VM.Execute(program,request,previous,budget,seconds)
    local rt=setmetatable({budget=budget or 12000,deadline=clock()+(seconds or .018),check=0,calls=0,line=1},RT)
    local ok,result=pcall(function()
        local state=previous and clone(previous) or dict()
        local outputs,cmd,logs={}, {}, {}
        local inports,outports={A=true,B=true,C=true,D=true},{A=true,B=true,C=true,D=true}
        for _,n in ipairs(request.extra_inputs or {}) do inports[n]=true end
        for _,n in ipairs(request.extra_outputs or {}) do outports[n]=true end
        local inputs=dict() for n in pairs(inports) do put(inputs,n,(request.inputs or {})[n] or 0,1) end
        local function scene(op,data,line)
            cmd.scene=cmd.scene or {}
            if #cmd.scene>=128 then problem(line,"Maximum 128 scene operations per tick") end data.op=op cmd.scene[#cmd.scene+1]=data
        end
        local c={state=state,inputs=inputs,position=fromLua(request.position or {0,0,0},0,true),velocity=fromLua(request.velocity or {0,0,0},0,true),
            owner_position=fromLua(request.owner_position or {0,0,0},0,true),dt=request.dt or .25,time=request.time or 0,tick=request.tick or 1,event=request.event or "tick",
            changed_inputs=fromLua(request.changed_inputs or {},0,true),holo_count=request.holo_count or 0,egp_linked=request.egp_linked==true,entities=fromLua(request.entities or {})}
        local function log(rt,args,kwargs,line)
            if #logs<12 then
                local sep=kwargs.sep or " " local ending=kwargs["end"] or ""
                if type(sep)~="string" or type(ending)~="string" then problem(line,"print separator must be a string") end
                local a={} for i,x in ipairs(args) do a[i]=repr(x) end
                logs[#logs+1]=(table.concat(a,sep)..ending):gsub("%z",""):sub(1,240)
            end return NONE
        end
        c.print=native(log)
        c.input=binding({"name"},nil,function(_,a,l) if not inports[a[1]] then problem(l,"Unknown input port "..repr(a[1])) end return inputs.data[a[1]] or 0 end)
        c.output=binding({"name","value"},nil,function(_,a,l) if not outports[a[1]] then problem(l,"Unknown output port "..repr(a[1])) end outputs[a[1]]=clamp(a[2],-1000000,1000000,l) end)
        c.wire_ports=binding({"inputs","outputs"},{[1]=seq({}),[2]=seq({})},function(r,a,l)
            local ins,outs=portNames(r,a[1],l),portNames(r,a[2],l) inports={A=true,B=true,C=true,D=true} outports={A=true,B=true,C=true,D=true}
            for _,n in ipairs(ins) do inports[n]=true if inputs.data[n]==nil then put(inputs,n,0,l) end end
            for _,n in ipairs(outs) do outports[n]=true end cmd.ports={inputs=ins,outputs=outs}
        end)
        c.text=binding({"value"},nil,function(_,a) cmd.text=repr(a[1]):gsub("[%z\r\n]"," "):sub(1,48) end) c.set_text=c.text
        c.color=binding({"r","g","b"},nil,function(_,a,l) cmd.color={clamp(a[1],0,255,l),clamp(a[2],0,255,l),clamp(a[3],0,255,l)} end)
        c.force=binding({"x","y","z"},nil,function(_,a,l) cmd.force={clamp(a[1],-5000,5000,l),clamp(a[2],-5000,5000,l),clamp(a[3],-5000,5000,l)} end)
        c.set_interval=binding({"seconds"},nil,function(_,a,l) cmd.interval=clamp(a[1],.1,10,l) end)
        c.stop=simpleNative(function() cmd.stop=true end)
        local rgb=seq({70,215,255,255},"tuple") local zero=seq({0,0,0},"tuple")
        c.holo=binding({"index","model","pos","scale","color","angles","relative"},
            {[2]="cube",[3]=seq({0,0,35},"tuple"),[4]=1,[5]=rgb,[6]=zero,[7]=true},function(r,a,l)
            local scale=a[4] if type(scale)=="number" then scale=seq({scale,scale,scale}) end
            scene("holo",{id=id(a[1],l),model=model(a[2],l),pos=triple(r,a[3],-16384,16384,l),scale=triple(r,scale,.03,12,l),
                color=rgba(r,a[5],l),angles=triple(r,a[6],-3600,3600,l),relative=truth(a[7])},l)
        end)
        c.holo_remove=binding({"index"},nil,function(_,a,l) scene("holo_remove",{id=id(a[1],l)},l) end)
        c.holo_clear=simpleNative(function(_,_,l) scene("holo_clear",{},l) end)
        c.egp_box=binding({"index","x","y","w","h","color","angle"},{[6]=rgb,[7]=0},function(r,a,l)
            scene("egp",{id=id(a[1],l),kind="box",x=clamp(a[2],-512,1024,l),y=clamp(a[3],-512,1024,l),w=clamp(a[4],0,1024,l),h=clamp(a[5],0,1024,l),color=rgba(r,a[6],l),angle=clamp(a[7],-3600,3600,l)},l)
        end)
        c.egp_circle=binding({"index","x","y","w","h","color"},{[5]=NONE,[6]=rgb},function(r,a,l)
            scene("egp",{id=id(a[1],l),kind="circle",x=clamp(a[2],-512,1024,l),y=clamp(a[3],-512,1024,l),w=clamp(a[4],0,1024,l),h=clamp(a[5]==NONE and a[4] or a[5],0,1024,l),color=rgba(r,a[6],l)},l)
        end)
        c.egp_line=binding({"index","x1","y1","x2","y2","color","width"},{[6]=rgb,[7]=1},function(r,a,l)
            scene("egp",{id=id(a[1],l),kind="line",x=clamp(a[2],-512,1024,l),y=clamp(a[3],-512,1024,l),x2=clamp(a[4],-512,1024,l),y2=clamp(a[5],-512,1024,l),color=rgba(r,a[6],l),width=clamp(a[7],1,20,l)},l)
        end)
        c.egp_text=binding({"index","text","x","y","size","color"},{[5]=24,[6]=seq({230,245,255,255},"tuple")},function(r,a,l)
            scene("egp",{id=id(a[1],l),kind="text",text=repr(a[2]):gsub("[%z\r\n]"," "):sub(1,240),x=clamp(a[3],-512,1024,l),y=clamp(a[4],-512,1024,l),size=clamp(a[5],8,80,l),color=rgba(r,a[6],l)},l)
        end)
        c.egp_remove=binding({"index"},nil,function(_,a,l) scene("egp_remove",{id=id(a[1],l)},l) end)
        c.egp_clear=simpleNative(function(_,_,l) scene("egp_clear",{},l) end)
        c.entity=binding({"name"},{[1]="target"},function(_,a,l)
            local n=alias(a[1],l) local info=c.entities.data and c.entities.data[n] if info then return info end
            local d=dict() put(d,"valid",false,l) return d
        end)
        c.ent_spawn=binding({"name","model","pos","angles","frozen","relative"},{[2]="crate",[3]=seq({0,0,40}),[4]=zero,[5]=true,[6]=true},function(r,a,l)
            scene("ent_spawn",{name=alias(a[1],l),model=model(a[2],l),pos=triple(r,a[3],-16384,16384,l),angles=triple(r,a[4],-3600,3600,l),frozen=truth(a[5]),relative=truth(a[6])},l)
        end)
        c.ent_remove=binding({"name"},nil,function(_,a,l) scene("ent_remove",{name=alias(a[1],l)},l) end)
        c.ent_pos=binding({"name","pos","relative"},{[3]=true},function(r,a,l) scene("ent_pos",{name=alias(a[1],l),pos=triple(r,a[2],-16384,16384,l),relative=truth(a[3])},l) end)
        c.ent_angles=binding({"name","angles","relative"},{[3]=true},function(r,a,l) scene("ent_angles",{name=alias(a[1],l),angles=triple(r,a[2],-3600,3600,l),relative=truth(a[3])},l) end)
        c.ent_color=binding({"name","color"},nil,function(r,a,l) scene("ent_color",{name=alias(a[1],l),color=rgba(r,a[2],l)},l) end)
        c.ent_force=binding({"name","force"},nil,function(r,a,l) scene("ent_force",{name=alias(a[1],l),force=triple(r,a[2],-5000,5000,l)},l) end)
        c.ent_freeze=binding({"name","frozen"},{[2]=true},function(_,a,l) scene("ent_freeze",{name=alias(a[1],l),frozen=truth(a[2])},l) end)
        local mathFields={pi=math.pi,tau=math.pi*2,e=math.exp(1)}
        for _,n in ipairs({"sin","cos","tan","asin","acos","atan","sqrt","floor","ceil","abs","exp","log","log10","atan2","fmod","deg","rad"}) do
            if math[n] then local f=math[n] mathFields[n]=simpleNative(function(_,a,l) local x={} for i,v in ipairs(a) do x[i]=number(v,l) end return bounded(f(unpack(x)),l) end) end
        end
        mathFields.degrees=mathFields.deg mathFields.radians=mathFields.rad
        mathFields.hypot=simpleNative(function(_,a,l) local total=0 for _,v in ipairs(a) do total=total+number(v,l)^2 end return bounded(math.sqrt(total),l) end)
        mathFields.pow=binding({"x","y"},nil,function(r,a,l) return r:bin("**",a[1],a[2],l) end)
        rt.math={tag="object",fields=mathFields}
        local g=env() local values=g.values
        values.ctx={tag="object",fields=c} values.math=rt.math values.print=c.print
        values.abs=binding({"x"},nil,function(_,a,l) return math.abs(number(a[1],l)) end)
        values.int=binding({"x"},{[1]=0},function(_,a,l) local v=type(a[1])=="string" and tonumber(a[1]) or a[1] v=number(v,l) return v<0 and math.ceil(v) or math.floor(v) end)
        values.float=binding({"x"},{[1]=0},function(_,a,l) return number(type(a[1])=="string" and tonumber(a[1]) or a[1],l) end)
        values.bool=binding({"x"},{[1]=false},function(_,a) return truth(a[1]) end)
        values.str=binding({"x"},{[1]=""},function(_,a,l) return checkedString(repr(a[1]),l) end)
        values.len=binding({"value"},nil,function(r,a,l) return #r:iter(a[1],l) end)
        values.round=binding({"x","digits"},{[2]=0},function(_,a,l) local f=10^math.floor(clamp(a[2],-8,8,l)) local v=number(a[1],l)*f return math.floor(v+.5)/f end)
        values.range=simpleNative(function(r,a,l)
            if #a<1 or #a>3 then problem(l,"range expects 1-3 arguments") end
            local start,stop,step=0,a[1],1 if #a>=2 then start,stop=a[1],a[2] end if #a==3 then step=a[3] end
            start,stop,step=number(start,l),number(stop,l),number(step,l)
            if start%1~=0 or stop%1~=0 or step%1~=0 or step==0 then problem(l,"range expects integer values and nonzero step") end
            local out={} local v=start
            while (step>0 and v<stop) or (step<0 and v>stop) do if #out>=MAX_ITEMS then problem(l,"range size limit") end r:charge(1,l) out[#out+1]=v v=v+step end
            return seq(out)
        end)
        for _,n in ipairs({"min","max","sum","all","any"}) do
            local name=n values[name]=simpleNative(function(r,a,l)
                if #a==1 and (tag(a[1])=="list" or tag(a[1])=="tuple" or tag(a[1])=="dict") then a=r:iter(a[1],l) end
                if name=="sum" then local total=0 for _,x in ipairs(a) do r:charge(1,l) total=bounded(total+number(x,l),l) end return total end
                if name=="all" or name=="any" then for _,x in ipairs(a) do r:charge(1,l) if name=="all" and not truth(x) then return false elseif name=="any" and truth(x) then return true end end return name=="all" end
                if #a==0 then problem(l,"Empty sequence") end local result=number(a[1],l)
                for _,x in ipairs(a) do r:charge(1,l) x=number(x,l) if (name=="min" and x<result) or (name=="max" and x>result) then result=x end end return result
            end)
        end
        values.list=binding({"items"},{[1]=seq({})},function(r,a,l) local t={} for _,v in ipairs(r:iter(a[1],l)) do r:charge(1,l) t[#t+1]=v end return seq(t) end)
        values.tuple=binding({"items"},{[1]=seq({})},function(r,a,l) local t={} for _,v in ipairs(r:iter(a[1],l)) do r:charge(1,l) t[#t+1]=v end return seq(t,"tuple") end)
        values.dict=simpleNative(function(_,a,l) if #a==0 then return dict() elseif #a==1 and tag(a[1])=="dict" then local d=dict() for _,k in ipairs(a[1].keys) do put(d,k,a[1].data[k],l) end return d end problem(l,"dict expects a dictionary") end)
        values.enumerate=binding({"items","start"},{[2]=0},function(r,a,l) local t={} local start=number(a[2],l) for i,v in ipairs(r:iter(a[1],l)) do r:charge(1,l) t[#t+1]=seq({start+i-1,v},"tuple") end return seq(t) end)
        values.zip=simpleNative(function(r,a,l) local lists={} local length=MAX_ITEMS for i,v in ipairs(a) do lists[i]=r:iter(v,l) length=math.min(length,#lists[i]) end if #a==0 then length=0 end local out={} for i=1,length do r:charge(1,l) local row={} for j,list in ipairs(lists) do row[j]=list[i] end out[i]=seq(row,"tuple") end return seq(out) end)
        local signal=rt:block(program,g)
        if signal then problem(rt.line,"Control flow outside function/loop") end
        if request.first and values.on_start then rt:call(values.on_start,{values.ctx},{},rt.line) end
        if values.on_input and #(request.changed_inputs or {})>0 and not cmd.stop then rt:call(values.on_input,{values.ctx},{},rt.line) end
        if values.on_tick and not cmd.stop then rt:call(values.on_tick,{values.ctx},{},rt.line) end
        local saved=clone(state) local encoded=json(saved)
        if #encoded>12000 then problem(rt.line,"State size limit (12 KB)") end
        return {ok=true,state=saved,state_json=encoded,outputs=outputs,commands=cmd,logs=logs}
    end)
    if not ok then return {ok=false,error=formatError(result)} end
    return result
end
