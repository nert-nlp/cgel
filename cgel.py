#!/usr/bin/env python3
"""
Library for parsing and manipulating CGEL trees in machine-readable
format, exposing useful helper functions.

@author: Aryaman Arora (@aryamanarora)
"""

from collections import defaultdict
import re, sys, traceback
from enum import Enum
from typing import List, Optional, Tuple
from pylatexenc.latexencode import unicode_to_latex

nWarn = 0
def eprint(*args, end='\n\n', increment=True, **kwargs):
    global nWarn
    print(*args, file=sys.stderr, end=end, **kwargs)
    if increment:
        nWarn += 1

GAP_SYMBOL = '--'

"""
Attributes that can decorate nodes in the .cgel format and their
corresponding names in the Node class.
CGEL_NODE_ATTRIBS = {':correct': 'correct', 
                     ':l': '_lemma',
                     ':note': 'note',
                     ':p': ['prepunct', 'postpunct'],
                     ':subp': 'substrings', 
                     ':subt': 'substrings', # note: shared with :subp
                     ':t': 'text',
                     ':xpos': 'xpos'}
"""

def trees(f, check_format=False, required_fields=[], empty='raise' or 'warn' or 'ignore'):
    """Given a file with trees and 2 lines of metadata each, iterate over trees.

    `empty` parameter specifies what to do if no tree is present in the file.
    """
    while True:
        headers = []
        tree_lines = []
        try:
            ln = next(f)
            if not ln.strip():
                continue
        except StopIteration:
            return # reached the end

        assert ln.startswith('#')
        headers.append(ln.strip())  # the first header line

        ln = next(f, None)

        while ln and ln.startswith('#'):
            headers.append(ln.strip())  # subsequent headers
            ln = next(f, None)

        if ln is None:  # we have seen one or more header lines but no following tree
            if empty=='ignore':
                return
            elif empty=='warn':
                print(f'No tree in {f.name}, ignoring', file=sys.stderr)
                return
            else:
                assert empty=='raise'
                raise

        while ln and ln.strip():
            assert '\t' not in ln, f"Tree line shouldn't contain tab character: {ln!r}"
            assert ln[0] in (' ', '('), f"Tree line starts with invalid character: {ln!r}"
            tree_lines.append(ln)
            ln = next(f, None)  # None in case of no blank line at the end of a file

        tree_lines[-1] = tree_lines[-1][:-1]    # remove newline at end of tree
        try:
            tree, = parse(''.join(tree_lines))
        except Exception as ex:
            ex.args += tuple(headers)
            raise

        # parse headers
        metadata = {}
        for header in headers:
            assert re.match(r'^# (\w+) = ', header),f'Invalid header line: {header}'
            _, k, _, v = header.split(' ',3)
            metadata[k] = v

        tree.sentid, tree.sentnum = metadata.get('sent_id'), metadata.get('sent_num')
        tree.text, tree.sent = metadata.get('text'), metadata.get('sent')
        tree.metadata = metadata

        for field in required_fields:
            assert field in metadata,f'Required field {field} not among header lines ({metadata.keys()})'

        if check_format:
            t = ''.join(tree_lines)
            u = tree.draw()
            assert t==u,linediff(t,u) + '\n' + repr((t[-3:],u[-3:]))
        yield tree

def linediff(a: str, b: str) -> str:
    """Given two strings, produce a string that shows a line-by-line comparison"""
    s = ''
    aa = a.splitlines()
    bb = b.splitlines()
    for i in range(len(aa)):
        aln = aa[i]
        if i<len(bb):
            bln = bb[i]
            if aln==bln:
                s += '= ' + aln + '\n'
            else:
                s += '< ' + aln + '\n' + '> ' + bln + '\n'
        else:
            s += '< ' + aln + '\n'
    if len(bb)>len(aa):
        for i in range(len(aa),len(bb)):
            s += '> ' + bb[i] + '\n'
    return s

def escape_str(s: str) -> str:  # for outputting a double-quoted string
    return s.replace('\\', '\\\\').replace('"', r'\"')

def quote(s):
    return '"' + escape_str(s) + '"'

def cgel_unquote(s):
    assert s[0]=='"',s
    s = s[1:]
    assert s[-1]=='"',s
    s = s[:-1]
    s = re.sub(r'[^"\\]|\"|\\', lambda m: m.group(0).replace('\\', '', 1), s)
    return s

def texquote(s):
    return unicode_to_latex(s).replace(',', '{,}').replace('[','{[}').replace(']','{]}')  # forest package doesn't like unescaped commas in terminals for some reason

class Node:
    def __init__(self, deprel: str, constituent: str, head: int, text: Optional[str]=None):
        self.deprel = deprel
        if constituent and '_' in constituent and len(constituent.split('_')[1]) == 1:
            self.constituent, self.label = constituent.split('_')
        elif constituent and ' / ' in constituent:
            self.label, self.constituent = constituent.split(' / ')
        else:
            self.constituent = constituent
            self.label = None
        self.text: Optional[str] = text
        self.head: int = head
        self.prepunct: list[str] = []
        self.postpunct: list[str] = []
        self.correct: Optional[str] = None
        self.substrings: Optional[list[str]] = None
        self.note: Optional[str] = None
        self.xpos: Optional[str] = None
        self._lemma = None  # UD lemma

        # coindexation nodes (i.e. gaps) should only hold a label
        if self.constituent:
            if len(self.constituent) == 1 and self.constituent.islower():
                self.label = self.constituent
                self.constituent = 'GAP'

    @property
    def lemma(self):
        """
        Lemma (canonical form) of the intended/correct word.
        If there is an explicit lemma specified with :l, use that.
        Otherwise, if there is an explicit correction with :correct, use that;
        else default to the surface form.
        If the correction is a deletion (:correct ""), the lemma defaults to None.
        """
        return self._lemma or self.correct or (self.text if self.correct!="" else None)

    @lemma.setter
    def lemma(self, lem: str):
        self._lemma = lem

    @property
    def lexeme(self):
        """
        The normalized string of a lexical node: the correction if present, otherwise the text.
        Note that the correction may be an empty string to indicate a spurious token.
        `None` indicates a nonlexical node (nonterminal or gap).
        """
        if self.correct is not None:
            return self.correct
        return self.text

    @property
    def isMod(self):
        return self.deprel in ('Mod', 'Mod_ext')

    @property
    def isSupp(self):
        return self.deprel in ('Supplement', 'Vocative')

    def __str__(self) -> str:
        cons = (f'{self.label} / ' if self.label else '') + self.constituent
        correction = f' :correct {quote(self.correct)}' if self.correct is not None else ''    # includes omitted words with no text
        lemma = f' :l {quote(self._lemma)}' if self._lemma else ''  # lemma explicitly different from the token form
        xpos = f' :xpos {quote(self.xpos)}' if self.xpos else ''    # xpos if specified
        suffix = ' :note ' + quote(self.note) if self.note else ''
        if self.text:
            s = f':{self.deprel} ({cons}' if self.deprel else f'({cons}'
            for p in self.prepunct:
                s += ' :p ' + quote(p)
            s += f' :t {quote(self.text)}'
            s += correction
            s += lemma
            s += xpos
            if self.substrings:
                for k,v in self.substrings:
                    s += ' ' + k + ' ' + quote(v)
            for p in self.postpunct:
                s += ' :p ' + quote(p)
            return s + suffix
        elif self.deprel:
            return f':{self.deprel} ({cons}' + correction + lemma + xpos + suffix
        else:
            return f'({cons}' + correction + lemma + xpos + suffix

    def ptb(self, gap_token_symbol: str='_.', complex_lexeme_separator: str='++') -> str:
        s = f'({self.constituent.replace("_","")}'
        if self.label:
            s += f'.{self.label}'
        if self.deprel:
            f = f'-{self.deprel.replace("-","").replace("PredComp/Comp","PCComp")}'
            assert '/' not in f,f
            s += f

        if self.correct or self.text:
            s += f' {(self.correct or self.text).replace(" ", complex_lexeme_separator)}'
        elif self.constituent=='GAP':
            s += f' {gap_token_symbol}'
        return s

    def tex(self, punct=True) -> str:
        """Produce LaTeX for just the syntactically important parts of the tree (no lemmas, XPOS, or subtokens)"""
        cons = self.constituent
        if '_' in cons:
            x, y = cons.split('_')
            cons = x + '\\textsubscript{' + y + '}'
        if self.label:
            cons += '\\idx{' + texquote(self.label) + '}'
        correction = f' ({texquote(self.correct)})' if self.correct is not None else ''    # includes omitted words with no text
        add_phantoms = False
        if punct:   # punctuation
            if self.prepunct:
                correction += r',label={left:\p{' + texquote(''.join(self.prepunct)) + r'}}'
            if self.postpunct:
                correction += r',label={right:\p{' + texquote(''.join(self.postpunct)) + r'}}'
            if len(''.join(self.prepunct))>1 or len(''.join(self.postpunct))>1:
                # add dummy (phantom) nodes to left and right of terminal to make room for punctuation
                add_phantoms = True
        suffix = r' \hlgreen{\Info}' if self.note else ''

        if self.deprel:
            d = self.deprel
            if 'Head' in d:
                suffix += ',edge={line width=1pt}' if d=='Head' else ',no edge'  # thicker line for head branch. however, handle fusion elsewhere
            if '_' in d:
                x, y = d.split('_')
                d = x + '\\textsubscript{' + y + '}'
            s = '[\\Node{' + d + '}{' + cons + '}' + suffix

            if add_phantoms:
                s += '[X,phantom]'

            if self.text:
                s += f'[{texquote(self.text)}{correction}]'
            elif correction:
                s += f'[{correction}]'
            elif self.constituent=='GAP':
                s += f'[--{correction}]'

            if add_phantoms:
                s += '[Y,phantom]'
        else:
            assert not self.text
            s = f'[{cons}' + suffix

        return s

# a wrapper for spans (node associated with left and right edges)
class Span:
    def __init__(self, left: int, right: int, node: Node):
        self.left = left
        self.right = right
        self.node = node

    def __str__(self):
        return f"Span({self.left}, {self.right}, \"{self.node}\")"

    def __repr__(self):
        return self.__str__()

class Tree:
    def __init__(self):
        self.tokens: dict[int,Node] = {}
        self.children: dict[int,list[int]] = defaultdict(list)
        self.labels = {}
        self.heads = {}
        self.mapping = {}
        self.sentid = None
        self.sentnum = None
        self.text = None
        self.sent = None
        self.metadata: dict[str,str] = {}

    def add_token(self, token: Optional[str], deprel: Optional[str], constituent: Optional[str], i: int, head: int):
        # print(token, deprel, constituent, i, head)
        if token is not None:
            if deprel == 'correct':
                self.tokens[head].correct = token
            elif deprel == 'l':
                self.tokens[head].lemma = token
            elif deprel == 'xpos':
                self.tokens[head].xpos = token
            elif deprel == 'subt':
                self.tokens[head].substrings = (self.tokens[head].substrings or []) + [(':subt', token)]
            elif deprel == 'subp':
                self.tokens[head].substrings = (self.tokens[head].substrings or []) + [(':subp', token)]
            elif deprel == 'p':
                if self.tokens[head].text:
                    self.tokens[head].postpunct += (token,)
                else:
                    self.tokens[head].prepunct += (token,)
            elif deprel == 'note':
                self.tokens[head].note = token
            else:
                self.tokens[head].text = token
        else:
            node = Node(deprel, constituent, head)

            # Don't actually unify the coindexed nodes.
            # They will remain separate constituents in the tree, but with
            # variables stored in the node's label.
            if node.constituent == 'GAP':
                pass
            elif node.label:
                self.labels[node.label] = i

            self.tokens[i] = node
            self.children[head].append(i)

    @property
    def size(self):
        return len(self.tokens)
    
    @property
    def length(self):
        return len([t for t in self.tokens if self.tokens[t].text is not None])
    
    @property
    def depth(self) -> int:
        return self._depth_rec(self.get_root(), 0)

    @property
    def root(self) -> int:
        return self.get_root()
        
    def _depth_rec(self, head: int, cur_depth: int) -> int:
        max_depth = cur_depth
        if self.tokens[head].constituent != 'GAP':
            for i in self.children[head]:
                max_depth = max(max_depth, self._depth_rec(i, cur_depth + 1))
        return max_depth
        

    def _mapping(self):
        count = 1
        for i in sorted(self.tokens.keys()):
            if self.tokens[i].text:
                self.mapping[i] = count
                count += 1

    def get_root(self) -> int:
        root = 0
        while self.tokens[root].head >= 0:
            root = self.tokens[root].head
        return root

    def leaves(self):
        return [t for i,t in sorted(self.tokens.items()) if not self.children.get(i)]

    def draw_rec(self, head: int, depth: int):
        result = ""
        result += '    ' * depth + str(self.tokens[head])
        if self.tokens[head].constituent != 'GAP':
            for i in self.children[head]:
                result += '\n' + self.draw_rec(i, depth + 1)
        result += ')'
        return result

    def draw(self, include_metadata: bool=False):
        """Generate PENMAN-notation string representation of the tree."""
        result = ''
        if include_metadata:
            for k, v in self.metadata.items():
                    result += f'# {k} = {v}\n'
        return result + self.draw_rec(self.get_root(), 0)

    def ptb_rec(self, head: int, depth: int, punct: bool=True, complex_lexeme_separator: str='++'):
        result = ''
        node = self.tokens[head]
        if punct:
            for p in node.prepunct:
                p = p.replace('(', '-LRB-').replace(')', '-RRB-')
                result += f'({p} {p}) ' # add constit for punctuation
        result += node.ptb(complex_lexeme_separator=complex_lexeme_separator)    # main contents of this node
        if node.constituent != 'GAP':
            # recursion to child nodes
            for i in self.children[head]:
                result += ' ' + self.ptb_rec(i, depth + 1, punct=punct, complex_lexeme_separator=complex_lexeme_separator)
        result += ')'
        if punct:
            for p in node.postpunct:
                p = p.replace('(', '-LRB-').replace(')', '-RRB-')
                result += f' ({p} {p})' # add constit for punctuation
        return result

    def ptb(self, punct: bool=True, complex_lexeme_separator: str='++'):
        """Generate PTB-style, single-line bracketed representation of the tree."""
        return self.ptb_rec(self.get_root(), 0, punct=punct, complex_lexeme_separator=complex_lexeme_separator)

    def tagging(self, gap_symbol: str=GAP_SYMBOL, complex_lexeme_separator: str="++"):
        """Generate string representation of tagged terminals."""
        return ' '.join(f'{gap_symbol if t.constituent == "GAP" else (t.correct or t.text).replace(" ",complex_lexeme_separator)}/{t.constituent.replace("_","")}{t.label and ("."+t.label) or ""}' for t in self.leaves())

    def drawtex_rec(self, head: int, depth: int, punct=True):
        n = self.tokens[head]
        result = ""
        result += '    ' * depth + n.tex(punct=punct)
        if self.tokens[head].constituent != 'GAP':
            cc = self.children[head]
            assert n.text or n.correct or cc,'Empty nonterminal due to old-style fusion: '+self.draw_rec(head,0)
            if any(self.tokens[c].deprel.startswith('Head-') or self.tokens[c].deprel.endswith('-Head') for c in cc):
                # this is an intermediate node--shift to the right; its first child has the fused functions
                amt = '1.5em' if len(cc)==1 else '4em'    # need more space if there are other children
                result += ', before drawing tree={x+=' + amt + '}'

            for i in cc:
                result += '\n' + self.drawtex_rec(i, depth + 1, punct=punct)
        result += ']'
        if n.deprel.endswith('-Head') or n.deprel.startswith('Head-'):
            skippedLevels = 0   # for the branch that goes to a non-immediate ancestor
            if n.deprel=='Det-Head':
                ancestor = self.tokens[n.head]
                while ancestor.constituent=='Nom':
                    ancestor = self.tokens[ancestor.head]
                    skippedLevels += 1
                assert ancestor.constituent=='NP'
            else:
                skippedLevels = 1   # as far as we know, Mod-Head, Head-Prenucles, etc. can't skip several levels
            # draw both incoming edges
            # branch to shallower parent (higher up in the tree)
            result += ' { \\draw[-' + (',line width=1pt' if n.deprel.startswith('Head-') else '')
            result += '] (!u' + 'u'*skippedLevels + '.south) -- ();'
            # branch to deeper parent
            result += ' \\draw[-' + (',line width=1pt' if n.deprel.endswith('-Head') else '')
            result += '] (!u.south) -- (); }'
        return result

    def drawtex(self, punct=True):
        """@punct: whether to include punctuation"""
        BEFORE = r'''
        \begin{forest}
        where n children=0{% for each terminal node
            font=\sffamily,
            fill=ltyellow,
            %tier=word          			% align at the "word" tier (bottom)
          }{%								% no false conditions, so empty
          },
        '''
        AFTER = r'''
        \end{forest}
        '''
        # tree part
        result = BEFORE + self.drawtex_rec(self.get_root(), 0, punct=punct)
        # footnotes for any :note fields
        notes = []
        for node in self.tokens.values():
            if node.note:
                notes.append(node.note)
        if notes:
            result += '\n\\node at (current bounding box.south)[yshift=-1cm]{\n'
            for n,note in enumerate(notes):
                notes[n] = f'({n+1}) ' + texquote(note)
            result += '; '.join(notes)
            result += '};'
        return result + AFTER

    def terminals(self, gaps: bool=False) -> list[Node]:
        return self._terminals_rec(self.get_root(), gaps=gaps)

    def _terminals_rec(self, cur: int, gaps: bool=False) -> list[Node]:
        result: list[Node] = []
        if self.tokens[cur].text or self.tokens[cur].correct:
            result.append(self.tokens[cur])

        if self.tokens[cur].constituent != 'GAP':
            for i in self.children[cur]:
                result.extend(self._terminals_rec(i, gaps=gaps))
        elif gaps:
            result.append(self.tokens[cur])

        return result

    def update_terminals(self, newterminals: list[Node], gaps: bool=False,
                         restore_old_cat: bool=False, restore_old_func: bool=False, restore_old_label: bool=False):
        """
        Replace terminal nodes with new ones from a list. They must match 1:1.
        Optionally, copy the already stored category, function, and/or label to the new terminals.
        (This supports annotation where the tree structure is updated iteratively, but
        tokenization is fixed, and `newterminals` are actually cached versions of terminals
        from prior to graphical tree editing.)
        """
        offsets = self._terminal_offsets_rec(self.get_root(), gaps=gaps)
        for i,newterm in zip(offsets, newterminals, strict=True):
            oldterm = self.tokens[i]
            newterm.head = oldterm.head # graft new terminal into existing tree structure
            self.tokens[i] = newterm
            if restore_old_cat:
                newterm.constituent = oldterm.constituent
            if restore_old_func:
                newterm.deprel = oldterm.deprel
            if restore_old_label:
                newterm.label = oldterm.label

    def _terminal_offsets_rec(self, cur: int, gaps: bool=False) -> list[int]:
        """Same as _terminals_rec() but return the offsets rather than the Nodes"""
        result: list[int] = []
        if self.tokens[cur].text or self.tokens[cur].correct:
            result.append(cur)

        if self.tokens[cur].constituent != 'GAP':
            for i in self.children[cur]:
                result.extend(self._terminal_offsets_rec(i, gaps=gaps))
        elif gaps:
            result.append(cur)

        return result

    def sentence(self, gaps: bool=False, punct: bool=False, double_period: bool=False, lexical_insertions: bool=False) -> str:
        """
        @gaps: Whether to include -- for gaps
        @punct: Whether to include punctuation external to the lexical token.
        These punctuations will be separated from lexical content by spaces.
        @double_period: Whether to produce a repeated '.' if the sentence contains an abbreviation with "."
        in the lexical token followed by "." punctuation.
        """
        return self.node_yield(self.get_root(), gaps=gaps, punct=punct, double_period=double_period, lexical_insertions=lexical_insertions)

    def node_yield(self, node: int, gaps: bool=False, punct: bool=False, double_period: bool=False, lexical_insertions: bool=False) -> str:
        s = ''
        for t in self._terminals_rec(node, gaps=gaps):
            if t.constituent=='GAP':
                s += ' ' + GAP_SYMBOL
            elif not t.text and not lexical_insertions:
                pass
            else:
                if punct:
                    for p in t.prepunct:
                        s += ' ' + p
                s += ' ' + (t.text or t.correct)
                if punct:
                    for p in t.postpunct:
                        if t.text and t.text.endswith('.') and p.startswith('.') and not double_period:
                            double_period = True    # only make the exception for the first postpunct
                            if len(p)>1:
                                s += ' ' + p[1:]
                        else:
                            s += ' ' + p
        return s.lstrip()

    def prune(self, string: str):
        self._prune_rec(self.get_root(), string)

    def _prune_rec(self, cur: int, string: str):
        removal = []
        if self.tokens[cur].constituent != 'GAP':
            for i in self.children[cur]:
                if self._prune_rec(i, string):
                    removal.append(i)
        if self.tokens[cur].deprel:
            if string in self.tokens[cur].deprel and len(self.children[cur]) == 0:
                return True
        for i in removal:
            self.children[cur].remove(i)

    def get_spans(self) -> Tuple[List[Span], str]:
        """Get all the constituents and their associated spans in the tree. Ignores tokens."""
        return self._get_spans_rec(self.get_root(), 0)

    def _get_spans_rec(self, cur: int, offset: int) -> Tuple[List[Span], str]:
        res: List[Span] = []
        string: str = ""

        # create the span for this constituent
        span = Span(offset, offset, self.tokens[cur])
        if self.tokens[cur].text is not None:
            txt = self.tokens[cur].text.replace(' ', '').replace('-', '').replace('\'', '')
            span.right = offset + len(txt)
            string += txt
        res.append(span)

        # recursively update based on children spans
        # current span has left bound based on leftmost child, right bound on rightmost child
        if self.tokens[cur].constituent != 'GAP':
            children = list(self.children[cur])
            # Special case for comparing with trees that have $ in orthographic order, before the amount.
            # In these cases, swap the order in the string to indicate these trees are of the same sentence, 
            # but leave the spans as is.
            hasInvertedDetHead = False
            lastHead = next((x for x,c in list(enumerate(children))[::-1] if self.tokens[c].deprel=='Head'), 9999999)
            if lastHead<9999999 and '"$"' in self.draw_rec(children[lastHead],0):
                amount = next((x for x,c in list(enumerate(children))[::-1] if self.tokens[c].deprel=='Det'), -1)
                if amount==-1:
                    # in one tree (for "over $300") it is :Head :Comp_ind
                    amount = next((x for x,c in list(enumerate(children))[::-1] if self.tokens[c].deprel=='Comp_ind'), -1)
                if lastHead<amount:
                    hasInvertedDetHead = True
                    det = children.pop(amount)
                    children.insert(lastHead, det)
                    for i in children:
                        add, add_string = self._get_spans_rec(i, offset)
                        string += add_string

            for i in self.children[cur]:
                add, add_string = self._get_spans_rec(i, offset)
                span.left = min(span.left, add[0].left)
                span.right = max(span.right, add[0].right)

                res.extend(add)
                offset = add[0].right
                if not hasInvertedDetHead:
                    string += add_string

        return res, string

    def merge_text(self, string: str):
        self._merge_text_rec(self.get_root(), string)

    def _merge_text_rec(self, cur: int, string: str):
        if self.tokens[cur].deprel:
            if string in self.tokens[cur].deprel:
                head = self.tokens[cur].head
                self.tokens[head].text = self.tokens[cur].constituent
                self.children[head].remove(cur)
                if self.tokens[cur].constituent != 'GAP':
                    for i in self.children[cur]:
                        self._merge_text_rec(i, string)
                        self.children[head].append(i)
                return
        if self.tokens[cur].constituent != 'GAP':
            for i in self.children[cur]:
                self._merge_text_rec(i, string)

    def to_conllu(self) -> str:
        self.get_heads()
        result = ""
        for key, token in dict(sorted(self.tokens.items())).items():
            if token.text and token.constituent != 'GAP':
                head, deprel = self.heads[key]
                head = self.mapping.get(head, 0)
                result += '\t'.join(map(str, [self.mapping[key], token.text, '_', token.constituent, '_', '_', head, deprel, '_', '_'])) + '\n'
        return result

    def get_heads(self):
        self._mapping()
        x = self._get_heads_rec(self.get_root())[0]
        self.heads[x[0]] = (0, 'Root' + x[1])

    def _get_heads_rec(self, cur: int):
        # base case: is text or is a gap
        if self.tokens[cur].text:
            return [[cur, self.tokens[cur].deprel + ':' + self.tokens[cur].constituent]]
        if self.tokens[cur].constituent == 'GAP':
            assert self.tokens[cur].label
            trg = self.labels[self.tokens[cur].label]
            x = self._get_heads_rec(trg)
            return [[x[0][0], self.tokens[cur].deprel + ':' + self.tokens[trg].constituent]]

        desc = []
        for i in self.children[cur]:
            add = self._get_heads_rec(i)
            if add[0][0]: desc.extend(add)
        desc.sort(key=lambda x: x[0])

        # find the "true" head, i.e. prioritise fused heads
        true_head = None
        for child, deprel in desc:
            if 'Head' in deprel and deprel != 'Head':
                true_head = child
                break
        if not true_head:
            for child, deprel in desc:
                if 'Head' in deprel:
                    true_head = child
                    break
        # non-headed relations -> pick the first one as head
        if not true_head:
            for child, deprel in desc:
                if deprel.split(':')[0] in ['Coordinate', 'Sentence', 'Flat']:
                    true_head = child
                    break
        if not true_head and len(desc) == 1:
            true_head = desc[0][0]

        # set heads of all non-head children to be their chosen head sibling
        for child, deprel in desc:
            if child != true_head:
                self.heads[child] = (true_head, deprel)

        return [[true_head, self.tokens[cur].deprel + ':' + self.tokens[cur].constituent]]

    def head_lemma(self, i: int) -> str:
        """Get the lemma of the Head word of this constituent"""
        j = i
        while self.children[j]:
            for c in self.children[j]:
                if self.tokens[c].deprel=='Head':
                    j = c
                    break
            else:   # no head found; could be Flat
                break
        return self.tokens[j].lemma

    def validate(self, require_verb_xpos=True, require_num_xpos=True, check_punct=True) -> int:
        """Validate properties of the tree. Returns number of non-fatal warnings/notices."""

        global nWarn

        # Lexical categories that project phrases vs. ones that don't
        LEX_projecting = {'N': 'Nom', 'N_pro': 'Nom', 'V': 'VP', 'V_aux': 'VP',
            'D': 'DP', 'P': 'PP', 'Adj': 'AdjP', 'Adv': 'AdvP', 'Int': 'IntP'}
        LEX_nonprojecting = {'Sdr', 'Coordinator'}
        LEX = LEX_projecting.keys() | LEX_nonprojecting

        NONTERM_ATOMIC = {'AdjP', 'AdvP', 'DP', 'Clause', 'Clause_rel', 'Coordination',
                          'IntP', 'Nom', 'NP', 'PP', 'PP_strand', 'VP',
                          'D@flat', 'N@flat', 'GAP'} # not including nonce categories like PP+NP

        FIXED_EXPRS = { # incomplete list!
            'D': {'a few', 'a little', 'many a', 'no one'},
            'P': {'as to', 'as for', 'as from', 'as per', # these 4 are described as fixed on p. 626
                  'as of', # not mentioned in CGEL but listed at https://simple.wiktionary.org/wiki/as_of
                  'as if', 'in case', 'in order', 'so long as', 'other than'},
            'Sdr': {'whether or not'}, # p. 1329
            'N_pro': {'us all', 'us both', 'you all', 'you both', 'them all', 'them both'} # p. 427
        }

        ALL_FUNCS = {'Comp', 'Comp_ind', 'Compounding', 'Coordinate', 'Det', 'Det-Head', 'DisplacedSubj',
                     'ExtraposedObj', 'ExtraposedSubj', 'Flat', 'Head', 'Head-Prenucleus', 'Marker',
                     'Marker-Head', 'Mod', 'Mod-Head', 'Obj', 'Obj_dir', 'Obj_ind', 'Particle',
                     'Postnucleus', 'PredComp', 'Prenucleus', 'Subj', 'Supplement', 'Vocative'}
        # except nonce functions

        # Fused functions
        FUSED = {'Det-Head', 'Head-Prenucleus', 'Mod-Head', 'Marker-Head'}

        VP_CORE_INT_DEPS = {'Obj', 'Obj_dir', 'Obj_ind', 'DisplacedSubj', 'Particle', 'PredComp'}
        VP_INT_DEPS = VP_CORE_INT_DEPS | {'Comp'}
        # ExtraposedSubj, ExtraposedObj go in a separate VP layer from other complements

        # Category names
        _or = lambda parts: r'(' + r'|'.join(parts) + r')'
        RE_CAT = r'^(' + _or(
            [_or(LEX),  # lexical category
             _or(NONTERM_ATOMIC) + r'(\+' + _or(NONTERM_ATOMIC) + r')*'] # plain or nonce nonterminal category
        ) + rf')$'
        RE_NUM = r'[0-9]|zero|^one|^two|three|four|five|six|seven|^eight|^nine|^ten\b|eleven|twelve|(thir|fif)teen|(twen|thir|fif)ty|hundred|thousand|(m|b|tr)illion'
        RE_NUM_EXCLUDE = r'[a-z][0-9]|old|s$'
        for node in self.tokens.values():
            assert re.match(RE_CAT, node.constituent),f'Invalid category name: {node.constituent!r}'
            if node.text and ' ' in node.text and node.text not in FIXED_EXPRS.get(node.constituent,()):
                eprint(f'Unregistered complex fixed {node.constituent} lexeme: {node.text}')

            # check XPOS if present and compatible with CGEL POS
            # also check if lemma accords with the XPOS
            if node.xpos:
                if node.xpos=='CD':
                    assert node.constituent in ('D','N'),(node.lexeme,node.constituent)
                    assert not re.search(RE_NUM_EXCLUDE, node.lexeme.lower()) and (
                            re.search(RE_NUM, node.lexeme.lower()) or len(node.lexeme)<=2 and re.search(RE_NUM, node.lemma.lower())
                        ),(node.lexeme,node.lemma)
                elif node.xpos=='LS':
                    assert node.constituent=='N'
                elif node.xpos=='MD':
                    assert node.constituent=='V_aux',(node.xpos,node.constituent)
                elif node.xpos in ('VB', 'VBD', 'VBG', 'VBN', 'VBP', 'VBZ'):
                    assert node.constituent in ('V','V_aux'),(node.xpos,node.constituent)
                else:
                    assert False,('Unexpected XPOS',node.xpos,node.lexeme,node.constituent)
            elif require_verb_xpos and node.constituent in ('V','V_aux'):
                eprint(f'Missing XPOS on {node.constituent} constituent (lexeme: {node.lexeme}) in sentence {self.sentid}')
            elif require_num_xpos and node.constituent in ('N','D') and node.lexeme and not re.search(RE_NUM_EXCLUDE, node.lexeme.lower()) and (
                re.search(RE_NUM, node.lexeme.lower()) or len(node.lexeme)<=2 and re.search(RE_NUM, node.lemma.lower()) # latter condition for k = thousand and other abbreviations expanded in lemma
            ):
                assert node.xpos=='CD',f'Number warranting :xpos "CD"? {node.lexeme} (xpos: {node.xpos})'

        def par_child_checks(p: int, par: Node, cc: List[int], children: List[Node], cc_non_supp: List[int]):
            for c,ch in zip(cc,children):
                try:

                    assert not any(x in ch.deprel.lower() for x in {'subject','object','modifier','determiner'}),f'"{ch.deprel}" should be abbreviated'

                    if ch.constituent in LEX:
                        assert ch.deprel!='Coordinate','Coordinates must be phrases\n'+self.draw_rec(p,0)

                    if ch.deprel=='Flat':
                        assert par.constituent in LEX,'Flat must be sublexical\n'+self.draw_rec(p,0)

                    c_d = (par.constituent,ch.deprel)

                    # Nonce-constituents
                    if '+' in ch.constituent:
                        if ch.deprel=='Head':
                            assert par.constituent==ch.constituent,self.draw_rec(p,0)
                        elif ch.deprel=='Coordinate' and par.constituent=='Coordination': # '+' in par.deprel and
                            pass
                        elif ch.constituent=='NP+Clause' and ch.deprel=='Comp' and par.constituent=='PP' and 'absolute' in (par.note or ''): # with-absolute
                            # May be revised in the future. https://github.com/nert-nlp/cgel/issues/55
                            pass
                        elif ch.constituent=='NP+Clause' and ch.deprel=='Supplement' and 'absolute' in (ch.note or ''): # unmarked absolute
                            # May be revised in the future. https://github.com/nert-nlp/cgel/issues/55
                            pass
                        else:
                            eprint(f'Unexpected context for {ch.constituent} in sentence {self.sentid}')

                    # N, Nom, D, DP, V, P, PP
                    if ch.constituent in ('N', 'N_pro'):
                        assert c_d in {('Nom','Head'), ('N', 'Flat')},repr(c_d) + ' ' + ch.constituent + " ## " + self.draw_rec(p,0)
                        if ch.deprel=='Head':
                            #assert all(self.tokens[x].deprel=='Comp' for x in cc if x!=c),'MISSING Nom?\n' + self.draw_rec(p,0)
                            if len(cc)==1 and par.head>=0 and self.tokens[par.head].constituent not in ('NP','Coordination') and self.tokens[par.head].deprel!='Coordinate':
                                # check that it's not a superfluous layer
                                assert any(self.tokens[x].deprel in ('Mod','Det') for x in self.children[par.head]),self.draw_rec(p,0)+'\n  SUPERFLUOUS Nom?'
                    elif ch.constituent=='NP':
                        assert ch.constituent=='NP' and (ch.deprel!='Head' or par.constituent=='NP'),self.draw_rec(p,0)
                        if par.constituent=='Nom':  # NP under Nom
                            # 2 hours Mod:[NP a day] is OK, but pre-head NP is not
                            rsisterfxns = [self.tokens[c1].deprel for c1 in cc[cc.index(c)+1:]]
                            assert (ch.constituent=='NP' and par.constituent=='Nom' and
                                    not any('Head' in f for f in rsisterfxns)),'Nom not NP should precede head of Nom: ' + repr((c,cc)) + ' '+self.draw_rec(p,0)
                    elif ch.constituent=='Nom':
                        # Postnucleus example: "neither the only -- nor even the most interesting -- [Nom:Postnucleus variety]"
                        assert ch.constituent=='Nom' and c_d in {('Nom','Head'), ('Nom','Mod'), ('NP','Head'), ('Coordination','Coordinate'), ('NP','Postnucleus')},self.draw_rec(p,0)
                    elif ch.constituent=='V':
                        assert ch.constituent=='V' and c_d in {('VP','Head')},self.draw_rec(p,0)
                    elif ch.constituent=='V_aux':
                        assert ch.constituent=='V_aux' and c_d in {('VP','Head'), ('Clause','Prenucleus')},self.draw_rec(p,0)
                        if c_d==('VP','Head') and par.deprel=='Prenucleus':
                            siblingfxns = [self.tokens[x].deprel for x in self.children[p] if not self.tokens[x].isSupp]
                            if len(siblingfxns)==1:
                                eprint(f'Extra VP layer above V_aux in subject-auxiliary inversion? "{ch.text}" in sentence {self.sentid}')
                    elif ch.constituent=='D':
                        assert ch.constituent=='D' and c_d in {('DP','Head'), ('D','Flat')},self.draw_rec(p,0)
                    elif ch.constituent=='DP':
                        if ch.deprel=='Marker':
                            # in coordination: "both old enough...and"
                            assert par.deprel=='Coordinate'
                        elif ch.deprel=='Mod' and par.constituent in ('AdjP','AdvP','VP') \
                            and any('Head' in self.tokens[x].deprel for x in cc[:cc.index(c)]):  # postmodifier
                                assert self.head_lemma(c) in ('enough','any','some'),(self.head_lemma(c)) # X enough; It didn't hurt any, p. 385
                        elif par.constituent=='AdjP':
                            # a little ADJ
                            assert ch.deprel=='Mod'
                        else:
                            assert c_d in {('NP','Det'), ('NP', 'Det-Head'), ('Nom','Det-Head'), ('Coordination','Coordinate'),
                                ('DP', 'Mod'), # many more
                                ('DP', 'Head'), # many more
                                ('Nom', 'Mod'), # the [Nom *many* women]
                                ('NP', 'Mod'),  # [NP all [NP my diagrams]] (external modifier)
                                ('AdvP', 'Mod'), # [DP [D a little]] easier
                                ('PP', 'Mod'),   # all over
                                ('VP', 'Mod'),   # they have all left
                                ('Coordination', 'Marker-Head') # or both
                            },ch.constituent + " ## " + self.draw_rec(p,0)
                    elif ch.constituent=='P':
                        assert ch.constituent=='P' and c_d in {('PP','Head'), ('PP','Mod'),  # back out
                            ('PP_strand','Head'), ('PP_strand','Mod')},self.draw_rec(p,0)
                    elif ch.constituent=='PP':
                        if ch.deprel=='Subj':
                            assert ch.note=='PP as subject (pp. 646-647)',self.draw_rec(p,0)+'\n  '+repr(c_d)
                        elif ch.deprel!='Supplement' and 'PP+' not in par.constituent and '+PP' not in par.constituent \
                            and self.head_lemma(c)!='along': # TODO: revisit "along with"
                            assert ch.constituent=='PP' and c_d in {('Nom','Comp'), ('Nom','Comp_ind'), ('VP','Comp'), ('VP','Particle'), ('VP','PredComp'),
                            ('AdjP','Comp'), ('AdvP','Comp'), ('AdjP','Comp_ind'), ('AdvP','Comp_ind'),
                            ('Nom','Mod'), ('VP','Mod'), ('AdjP','Mod'), ('AdvP','Mod'),
                            ('Nom','Mod-Head'), # the above
                            ('DP','Comp'),  # [DP more/less/fewer [PP than...]] (p. 432)
                            ('NP','Det'),   # [about 30] seconds
                            ('NP','Mod'),   # [at least] half
                            ('DP','Mod'),   # [DP [at least] 30] seconds
                            ('PP','Head'),   # [PP seconds [PP into his address]]
                            ('PP','Comp'),  # out of...
                            ('PP','Mod'),   # over to... (directional) TODO: revisit cf. "back out"
                            ('Clause','Prenucleus'), ('Clause_rel','Prenucleus'), ('Clause','Mod'), ('Clause_rel','Mod'),
                            ('Clause_rel','Head-Prenucleus'), # [PP where] I come from
                            ('PP','Postnucleus'),   # [PP [Coordination [on [top of --]] or [beside --]] the couch]
                            ('Clause','Postnucleus'), ('VP','Postnucleus'), ('AdjP','Postnucleus'),
                            ('Coordination','Coordinate'), ('Nom','Compounding')},self.draw_rec(p,0)+'\n  '+repr(c_d)
                    elif ch.constituent=='PP_strand':
                        assert c_d in {('VP','Comp'), ('Nom','Comp')},(c_d,self.draw_rec(p,0))
                        # 2nd one is marginal: "my favorite playwright is Lorraine Hansberry who I am writing a [book about --] that -- will be released"
                    elif ch.constituent=='Coordinator':
                        assert ch.constituent=='Coordinator' and ch.deprel.startswith('Marker'),self.draw_rec(p,0)
                        if par.head>=0 and not par.isSupp and self.tokens[par.head].constituent!='Coordination' and ch.deprel!='Marker-Head':
                            eprint(f'Coordinator in invalid context? "{ch.text}" in sentence {self.sentid}')
                    elif ch.constituent=='Sdr':
                        assert ch.constituent=='Sdr'
                        assert ch.deprel in ('Marker', 'Marker-Head')   # Marker-Head for elliptical stranding "to"
                        if ch.lemma=='to':
                            assert par.constituent=='VP',self.draw_rec(p,0)
                        else:
                            assert par.constituent in ('Clause','Clause_rel'),self.draw_rec(p,0)

                    elif ch.constituent=='Clause':
                        assert ch.constituent=='Clause' and c_d!=('Clause_rel', 'Head'),self.draw_rec(p,0)
                        assert ch.constituent=='Clause' and c_d!=('Clause', 'Comp'),self.draw_rec(p,0)
                        assert ch.constituent=='Clause' and (par.constituent!='NP' or ch.deprel in ('Supplement','Comp_ind')),self.draw_rec(p,0)
                        if par.constituent=='Nom':
                            rsisterfxns = [self.tokens[c1].deprel for c1 in cc[cc.index(c)+1:]]
                            assert (ch.constituent=='Clause' and par.constituent=='Nom' and
                                    not any('Head' in f for f in rsisterfxns)),'VP not Clause should precede head of Nom: ' + repr((c,cc)) + ' '+self.draw_rec(p,0)
                    elif ch.constituent=='Clause_rel':
                        assert ch.constituent=='Clause_rel' and c_d!=('Clause', 'Head'),self.draw_rec(p,0)

                    # VP, Clause_rel
                    if ch.constituent=='VP':
                        if not ch.isSupp:
                            assert c_d in {('Clause','Head'), ('Clause_rel','Head'), ('Clause','Prenucleus'),
                                ('VP','Head'), ('Nom','Mod'), ('Nom','Mod-Head'), # "the following"
                                ('Coordination','Coordinate'), ('Nom','Compounding')},self.draw_rec(p,0)
                            if c_d==('Clause','Prenucleus'):
                                # unmodified V_aux should not project a VP
                                if len(self.children[c])>1:
                                    # ...but this could be [VP V] in another inversion construction ("attached are...")
                                    gc = self.children[c][0]
                                    gch = self.tokens[gc]
                                    assert gch.deprel=='Head' and gch.constituent=='V',self.draw_rec(p,0)
                            elif c_d==('VP','Head'):    # VP as head of VP
                                # Check that internal complements are not split unnecessarily into multiple VP layers
                                # (the only reason to do this is if they are separated linearly by a Mod)
                                daughterfxns = [self.tokens[x].deprel for x in cc if not self.tokens[x].isSupp]
                                siblingfxns = [self.tokens[x].deprel for x in self.children[c] if not self.tokens[x].isSupp]
                                assert not (set(daughterfxns)&VP_INT_DEPS and set(siblingfxns)&VP_INT_DEPS),self.draw_rec(p,0)
                            elif ch.deprel=='Mod':
                                assert any(x.deprel=='Head' for x in children[cc.index(c):]),'post-head modifier cannot be VP (should it be a Clause?)\n'+self.draw_rec(p,0)
                        if ch.deprel=='Comp':
                            eprint(f'VP should not be :Comp in {par.constituent} in sentence {self.sentid}')
                        elif ch.deprel=='Coordinate' and par.deprel=='Comp':
                            eprint(f'VP Coordination should not be :Comp in sentence {self.sentid}')
                    elif ch.constituent=='V' and ch.deprel=='Prenucleus':
                        eprint(f'Prenucleus should be VP or V_aux, not {ch.constituent} in sentence {self.sentid} {self.metadata.get("alias","/").rsplit("/",1)[1]}')
                    elif ch.constituent=='Clause_rel' and not ch.isSupp:
                        assert c_d in {('Nom','Mod'), ('PP','Mod'), ('AdjP','Mod'), ('AdvP','Mod'),
                            ('Clause','Postnucleus'), ('Clause_rel','Postnucleus'),   # it-cleft
                            ('Clause_rel','Head'), ('Coordination','Coordinate')},self.draw_rec(p,0)
                        handled = False
                        if c_d==('Nom','Mod') and cc_non_supp.index(c)==0:
                            assert len(cc_non_supp)==1
                            # ch is outer RC of a fused relative
                            # with a Head-Prenucleus and inner RC as Head
                            gc = self.children[c][0]
                            assert self.tokens[gc].deprel=='Head-Prenucleus'
                            handled = True

                        # The sister of the relative clause that heads its parent constituent is usually coindexed with the gap.
                        # However, CGELBank uses Clause_rel for two layers in many cases.
                        # - In a fused relative we want the sister of the inner Clause_rel.
                        # - In a subject WH-relative we want the sister of the inner Clause_rel.
                        # - In a that-relative we want the sister of the outer Clause_rel (the inner one incorporates the Marker).
                        # - In a bare relative, there is just one Clause_rel, so we want its sister.
                        # - In an it-cleft, the sister is the copular clause. It contains the gap antecedent within its VP.


                        #hasHigherRC = (c_d==('Clause_rel','Head') or c_d==('Coordination','Coordinate') and self.tokens[par.head].constituent=='Clause_rel')
                        # go upward to the highest RC layer of which ch is the head/coordinate
                        higherRC = ch
                        iHigherRC = c
                        while (self.tokens[higherRC.head].constituent=='Clause_rel' and higherRC.deprel=='Head') or (self.tokens[higherRC.head].constituent=='Coordination' and higherRC.deprel=='Coordinate'):
                            iHigherRC = higherRC.head
                            higherRC = self.tokens[iHigherRC]

                        hasLowerRC = any(self.tokens[x].deprel=='Head' and self.tokens[x].constituent=='Clause_rel' for x in self.children[c])
                        hasLowerThatRC = False
                        if hasLowerRC:
                            gc = self.children[c][0]
                            gch = self.tokens[gc]
                            if gch.constituent=='Sdr':
                                assert gch.deprel=='Marker'
                                hasLowerThatRC = True
                        #assert c_d==('Coordination','Coordinate') or not (hasLowerRC and higherRC is not ch),self.draw_rec(c,0) # doesn't take into account adjunct to RC

                        # get the 'sister' - element before the 'ch' relative clause (prenucleus, marker, or head noun depending on the type of RC)
                        if higherRC.constituent=='Coordination':
                            assert higherRC.deprel=='Mod'   # bare coordinated RCs
                            # get nominal head sister
                            xx = [y for y in self.children[higherRC.head] if not self.tokens[y].isSupp]
                            assert xx.index(iHigherRC)>0
                            isister = xx[xx.index(iHigherRC)-1]
                        elif higherRC is not ch:
                            # earlier constituent within the higher RC (could be multiple layers up due to coordination etc.)
                            xx = [x for x in self.children[iHigherRC] if not self.tokens[x].isSupp]
                            if c in xx:
                                y = c
                            elif p in xx:
                                y = p
                            elif par.head in xx:
                                y = par.head
                            assert xx.index(y)>0,y #self.draw_rec(iHigherRC,0)
                            isister = xx[xx.index(y)-1] # if this fails we may have to look at p.head
                            del y
                        elif cc_non_supp.index(c)>0:
                            isister = cc_non_supp[cc_non_supp.index(c)-1]
                        else:   # e.g. the outer RC of a fused relative
                            isister = None

                        sister = self.tokens[isister] if isister is not None else None
                        if sister and sister.constituent=='Sdr':
                            assert sister.lemma in ('that','for'),(self.sentid, self.draw_rec(isister,0))
                            assert sister.deprel=='Marker'
                            handled = True
                        elif (not hasLowerRC) or hasLowerThatRC:
                            assert not handled

                            if higherRC is not ch and higherRC.constituent!='Coordination':
                                assert 'Prenucleus' in sister.deprel,self.draw_rec(isister,0)
                                antecedent = sister
                            else:
                                assert 'Head' in sister.deprel,(c_d,par.constituent,sister.constituent,sister.deprel)
                                if higherRC.deprel=='Postnucleus':  # it-cleft
                                    assert sister.constituent in ('Clause', 'Clause_rel')

                                    # TODO: subject should be 'it' (but could be in subj-aux inversion)
                                    # verb should be copula/Vaux
                                    vp, = [x for x in self.children[isister] if self.tokens[x].deprel=='Head']
                                    assert self.tokens[vp].constituent=='VP'
                                    v, = [x for x in self.children[vp] if self.tokens[x].deprel=='Head']
                                    assert self.tokens[v].constituent=='V_aux',self.tokens[v].constituent
                                    assert self.tokens[v].lemma=='be' or (self.tokens[v]._lemma is None and self.tokens[v].lemma in ("'s","is","am","are","was","were","been","being")),self.tokens[v].lemma
                                    pc, = [x for x in self.children[vp] if self.tokens[x].deprel=='PredComp']
                                    # antecedent is the PredComp within the sister-clause
                                    antecedent = self.tokens[pc]
                                else:
                                    if sister.constituent=='Coordination':
                                        # ensure it's a nominal coordination
                                        assert all(self.tokens[x].constituent=='Nom' for x in self.children[isister]),self.draw_rec(p,0)
                                    else:
                                        assert sister.constituent in ('N','N_pro','Nom','DP'),self.draw_rec(p,0)
                                    antecedent = sister

                            # sister-antecedent is usually coindexed with the gap (exception: resumptive pronoun)
                            if antecedent.label is None:
                                RESUMPT_EXCEPTIONS = ['Tree Here-sThePaper-0']
                                if self.sentid not in RESUMPT_EXCEPTIONS:
                                    eprint('RC head missing coindexation (if not resumptive pronoun)?', self.draw_rec(isister,0), 'in', self.sentid)
                            else:
                                assert f'({antecedent.label} / GAP)' in self.draw_rec(p,0),f'Relative clause must have GAP.{antecedent.label}:\n'+self.draw_rec(p,0)
                            handled = True
                        #assert handled, self.draw_rec(p,0)

                    # Functions
                    if '+' not in ch.deprel and ch.deprel not in ALL_FUNCS:
                        eprint(f'Unknown function: {ch.deprel} in', self.sentid)
                    if ch.deprel in ('Obj','Obj_dir','Obj_ind','DisplacedSubj'):
                        assert ch.constituent in ('NP','GAP','Coordination'),self.draw_rec(p,0)
                        if sum(1 for sib in self.children[p] if self.tokens[sib].deprel==ch.deprel)>1:
                            eprint(f'Constituent has multiple {ch.deprel} dependents: should be Obj_ind and Obj_dir? in', self.sentid)
                        elif ch.deprel in ('Obj_dir','Obj_ind'):
                            if not {'Obj_dir','Obj_ind'} <= {self.tokens[sib].deprel for sib in self.children[p]}:
                                eprint('Obj_ind requires Obj_dir and vice versa in',self.sentid)
                        if par.constituent!='VP':
                            assert ch.deprel=='Obj'
                            assert par.constituent.startswith('PP') or '+' in par.constituent or par.constituent=='AdjP' and '"worth"' in self.draw_rec(p,0),self.draw_rec(p,0)
                    elif ch.deprel=='Subj':
                        assert ch.constituent in ('NP','PP','Clause','GAP','Coordination')
                        assert par.constituent in ('Clause','Clause_rel') or ('+' in par.constituent and 'Clause' in par.constituent),self.draw_rec(p,0)
                    elif ch.deprel in ('ExtraposedSubj','ExtraposedObj'):
                        assert ch.constituent in ('NP','Clause','GAP','Coordination')
                        assert par.constituent=='VP',self.draw_rec(p,0)
                        gpar = self.tokens[par.head]
                        # should be the outermost VP layer, and VP should be head of the clause
                        assert gpar.constituent in ('Clause','Clause_rel') and par.deprel=='Head'
                    elif ch.deprel=='Particle':
                        assert ch.constituent=='PP'
                        assert par.constituent=='VP'
                    elif ch.deprel=='PredComp':
                        assert ch.constituent!='AdvP'
                        assert par.constituent=='VP' or '+' in par.constituent or par.constituent=='PP' and self.tokens[cc[0]].lemma=='as',self.draw_rec(p,0)
                    elif ch.deprel=='Marker':
                        assert ch.constituent in ('Coordinator','Sdr','DP'),self.draw_rec(p,0)  # DP for "both" (X and Y)
                    elif ch.deprel=='Det':
                        assert ch.constituent in ('DP','NP') or ch.constituent=='PP' and re.search(r'\(P :t "(about|around|over|under)"\)', self.draw_rec(c,0)),self.draw_rec(p,0)
                        assert cc_non_supp.index(c)==0,self.draw_rec(p,0)  # prohibit Head before Det. Note that "$300" in the tree should be "300 $"
                    elif ch.deprel in FUSED:
                        assert cc.index(c)==0
                        assert par.head>-1,self.draw_rec(p,0)
                        gpar = self.tokens[par.head]
                        ancestry = (gpar.constituent, par.deprel, par.constituent)
                        if ch.deprel=='Head-Prenucleus':
                            assert ancestry[0] in ('Nom', 'PP', 'AdjP', 'AdvP')
                            assert ancestry[1:] == ('Mod', 'Clause_rel'),self.draw_rec(p,0)
                            assert ch.constituent in ('NP', 'PP', 'AdjP', 'AdvP')
                            sib = self.tokens[cc[1]]
                            assert sib.deprel=='Head'
                            assert sib.constituent=='Clause_rel'
                        elif ch.deprel=='Det-Head':
                            assert ancestry[0] in ('NP', 'Nom') and ancestry[1:] == ('Head', 'Nom'),self.draw_rec(p,0)
                            assert ch.constituent in ('DP','NP') # NP: e.g. "mine"
                        elif ch.deprel=='Mod-Head':
                            assert ancestry == ('Nom', 'Head', 'Nom'),self.draw_rec(p,0)
                            assert ch.constituent in ('AdjP', 'VP', 'PP')
                        elif ch.deprel=='Marker-Head':
                            etc_ancestry = ('NP', 'Head', 'Nom')
                            to_ancestry = ('VP', 'Head', 'VP')
                            both_ancestry = ('Coordination', 'Head', 'Coordination')
                            if ancestry==etc_ancestry:  # "etc."
                                assert ch.constituent=='Coordinator'
                                assert gpar.deprel=='Coordinate'
                            elif ancestry==both_ancestry:   # "or both"
                                assert ch.constituent=='DP'
                                assert gpar.deprel=='Coordinate'
                            else:   # "to" in elliptical stranding ("I don't want to!")
                                assert ancestry==to_ancestry
                                assert ch.constituent=='Sdr'
                                assert gpar.deprel=='Head'
                                assert self.tokens[gpar.head].constituent=='Clause'
                            assert len(cc)==1   # no siblings

                    # Any kind of pre/postnucleus should normally trigger a GAP...unless it's an it-cleft, where the postnucleus contains the gap
                    if ch.deprel in ('Prenucleus', 'Head-Prenucleus', 'Postnucleus'):
                        if ch.label is None:
                            assert (ch.constituent=='NP' and par.constituent!='Clause_rel') or \
                                (ch.constituent=='Clause_rel' and ch.deprel=='Postnucleus' and par.constituent in ('Clause','Clause_rel')),self.draw_rec(p,0)

                    # Check that gap is not coindexed to an ancestor
                    if ch.constituent=='GAP':
                        ancestor = par
                        while ancestor:
                            assert ancestor.label!=ch.label,self.draw_rec(p,0)
                            # if ch.label=='z':
                            #     eprint(ancestor.constituent, ancestor.label)
                            if ancestor.head == -1:
                                ancestor = None
                                break
                            # if ch.label=='z':
                            #     eprint(self.draw_rec(ancestor.head,0))
                            ancestor = self.tokens[ancestor.head]

                    # Lexical Projection Principle
                    if ch.constituent in LEX_projecting:
                        if ch.deprel=='Flat':
                            assert par.constituent==ch.constituent and ch.constituent in {'D','N'}
                        else:
                            # lexical item should project a phrasal category
                            if not (ch.deprel=='Head' and par.constituent==LEX_projecting[ch.constituent]):
                                if ch.deprel=='Prenucleus' and ch.constituent=='V_aux':
                                    # exception: Clause :Prenucleus V_aux
                                    pass
                                elif ch.deprel=='Head' and ch.constituent=='P' and par.constituent=='PP_strand':
                                    # PP_strand as alternative to PP
                                    pass
                                else:
                                    eprint("LEXICAL PROJECTION FAILURE\n"+self.draw_rec(p,0))
                            # and that phrase MAY contain complements/modifiers (change from before)
                            # i.e. if the parent node is unary, there should not be a grandparent node of the same type
                            if len(cc_non_supp)==1:
                                gpar = self.tokens[par.head]
                                if par.constituent==gpar.constituent and ch.deprel==par.deprel=='Head' and gpar.deprel!='Coordinate':
                                    eprint('Lexical node is too deep:', self.draw_rec(c,0))
                    # # Lexical category cannot be Mod or sister to Mod
                    # if ch.constituent in LEX and any(child.isMod for child in children):
                    #     if ch.constituent=='V_aux' and ch.deprel=='Head' and par.constituent=='VP':
                    #         # [VP [V_aux is] [AdvP not]] and similar are OK
                    #         pass
                    #     else:
                    #         eprint(f'Lexical node {ch.constituent} "{ch.text}" should not be sister to :Mod in sentence {self.sentid}')

                except AssertionError as ex:
                    eprint('catching AssertionError in cgel.py #1')
                    eprint(ex, increment=False, end='\n')
                    traceback.print_tb(ex.__traceback__, limit=1)
                    print('', file=sys.stderr)


        # Invalid rules
        for p, cc in self.children.items():
            if p == -1: continue  # root

            par = self.tokens[p]

            children = [self.tokens[c] for c in cc]
            cc_non_supp = [c for c in cc if not self.tokens[c].isSupp]

            # Heads
            if par.constituent not in ('Coordination','MultiSentence') and '+' not in par.constituent and cc:   # don't count terminals
                headFxns = [x.deprel for x in children if 'Head' in x.deprel.split('+') or any('-Head' in y for y in x.deprel.split('+'))]  # excludes Head-Prenucleus because there the Head part isn't local
                if len(headFxns) != 1 and not all(x.deprel in {'Flat','Compounding'} for x in children):
                    if len(headFxns)==0 and len(children)==1 and children[0].constituent=='Clause_rel' and children[0].deprel=='Mod':
                        # outer Clause_rel of fused relative - will be checked below
                        pass
                    else:
                        eprint(f'{par.constituent} has {"zero" if len(headFxns) == 0 else "multiple"} heads {headFxns} out of {[x.deprel for x in children]} (incorrect handling of fusion?) in sentence {self.sentid}')

            par_child_checks(p, par, cc, children, cc_non_supp)

            try:

                # Coordinate structures (and MultiSentence)
                if par.constituent=='Coordination':
                    for c in cc:
                        ch = self.tokens[c]
                        if ch.deprel=='Coordinate':
                            # could be unmarked or marked coordinate
                            dd = [d for d in self.children[c] if self.tokens[d].deprel not in ('Supplement','Vocative')]
                            if len(dd)>0 and self.tokens[dd[0]].deprel=='Marker':
                                # Note that the Marker may be part of the coordination construction (Coordinator or D),
                                # or may be a Sdr in an unmarked coordinate (coordination of clauses).
                                # Either way, it should have a Head.
                                assert len(dd)==2,self.draw_rec(c, 0)
                                d0 = self.tokens[dd[0]]
                                d1 = self.tokens[dd[1]]
                                if d1.deprel!='Head' or d1.constituent!=ch.constituent:
                                    eprint(f'Invalid coordination structure: {d1.deprel}:{d1.constituent} in {ch.constituent} in sentence {self.sentid}')
                        else:
                            assert ch.deprel in ('Head','Marker','Marker-Head','Supplement'),self.draw_rec(p, 0)
                elif par.constituent=='MultiSentence':
                    assert all(self.tokens[c].deprel=='Coordinate' for c in cc)
                else:
                    for c in cc:
                        ch = self.tokens[c]
                        if ch.deprel=='Coordinate':
                            eprint(f':Coordinate is invalid under {par.constituent} (parent must be Coordination or MultiSentence) in sentence {self.sentid}')
                        elif ch.deprel=='Head' and ch.constituent=='Coordination' and len(cc)==1:
                            # Coordination as unary head of an X should not be of X types
                            dd = [d for d in self.children[c] if self.tokens[d].deprel=='Coordinate']
                            ddcats = [self.tokens[d].constituent for d in dd]
                            if par.constituent in ddcats:
                                if c!=cc[0] and self.tokens[cc[cc.index(c)-1]].deprel=='Marker':    # TODO: obsolete by unary condition?
                                    # (X :Marker M :Head (Coordination :Coordinate X ...))
                                    # `par`              `ch`                     `d`
                                    # M could be a coordinator or subordinator
                                    pass
                                else:
                                    eprint(f'Possibly invalid coordination structure: coordinates {" ".join(ddcats)} under Head of {par.constituent} in sentence {self.sentid}',
                                        self.draw_rec(p, 0), sep='\n')

                # :Mod dependents
                if len(cc_non_supp)>1 and p>=0:
                    fxns = [self.tokens[c].deprel for c in cc_non_supp]
                    if 'Mod' in fxns:
                        if (len(fxns)>2 or not set(fxns)&{'Head','Det-Head','Mod-Head'} and '+' not in par.constituent):
                            eprint(f':Mod dependent should only be sister to Head (not counting Supplements) in sentence {self.sentid}', fxns)
                        # else: # TODO
                        #     head, = [self.tokens[c] for c in cc if self.tokens[c].deprel=='Head']
                        #     assert head.constituent in ('NP','VP','AdjP','AdvP','PP'),self.draw_rec(p, 0)

                # Unary rules
                if len(cc_non_supp)==1 and p>=0:
                    c = cc_non_supp[0]
                    ch = self.tokens[c]
                    assert c>=0 and p>=0,(p,cc_non_supp,ch.deprel)
                    if ch.constituent=='GAP':
                        eprint(f'GAP cannot be child of unary rule: {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    elif 'Head' not in ch.deprel and ch.deprel!='Compounding': # X -> NonHead:Y
                        assert self.children[c],self.draw_rec(p,0)
                        if self.tokens[self.children[c][0]].deprel.startswith('Head-'): # par.deprel=='Head' and
                            # fusion (first child of `ch` is :Head-Prenucleus, and the Head part of the function really belongs with `ch`)
                            pass
                        else:
                            eprint(f'Invalid unary rule - no head? {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    elif ch.constituent==par.constituent: # X -> Head:X
                        assert ch.deprel=='Head'
                        assert self.children[c],self.draw_rec(p,0)
                        if not self.tokens[self.children[c][0]].deprel.endswith('-Head'):   # if there is fusion, then `ch` is really binary
                            eprint(f'Invalid unary rule - superfluous? {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    elif ch.constituent=='Coordination':    # e.g. X -> Head:Coordination
                        assert ch.deprel=='Head'
                        eprint(f'Invalid unary rule - Coordination? {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    elif ch.deprel in ('Compounding','Det-Head','Mod-Head','Marker-Head') or (ch.constituent,par.constituent) in {('Nom','NP'),('VP','Clause'),('VP','Clause_rel')}:
                        pass
                    elif ch.constituent not in LEX_projecting:
                        eprint(f'Invalid unary rule - not a lexical projection? {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    else:
                        gpar = self.tokens[par.head]
                        if par.constituent==gpar.constituent and ch.deprel==par.deprel=='Head' and not (gpar.deprel=='Coordinate' and any(self.tokens[d].deprel=='Marker' for d in self.children[par.head])):
                            # marked coordinates are an exception
                            eprint(f'Invalid unary rule - superfluous lexical projection? {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                elif len(cc_non_supp)>1:   # binary+ rules
                    ch_non_supp = [ch for ch in children if not ch.isSupp]
                    if all(ch.constituent=="GAP" for ch in ch_non_supp):
                        if "fully-gapped-ok" not in (par.note or ''):
                            eprint(f'At least one non-Supplement dependent must not be a gap: {par.constituent} -> {ch.deprel}:{ch.constituent} in sentence {self.sentid}')
                    if len(cc_non_supp)>2: # more-than-binary rules
                        ch_deprels_non_supp = [ch.deprel for ch in ch_non_supp]
                        if par.constituent=='Coordination':
                            assert set(ch_deprels_non_supp)=={'Coordinate'}
                        elif par.constituent=='VP':
                            if not set(ch_deprels_non_supp)<=VP_INT_DEPS | {'Head'}:
                                eprint('Mixing of core and non-core VP-internal functions (e.g. Obj and Comp):', ch_deprels_non_supp)
                        elif par.constituent=='PP':
                            # PP double complementation (p. 641)
                            if ch_deprels_non_supp != ['Head', 'Obj', 'Comp'] or not any(ch.lemma=="from" for ch in ch_non_supp):
                                eprint('Invalid double complementation in PP?:', ch_deprels_non_supp)
                        else:
                            assert set(ch_deprels_non_supp)=={'Flat'},self.draw_rec(p,0)

            except AssertionError as ex:
                eprint('catching AssertionError in cgel.py #2')
                eprint(ex, increment=False, end='\n')
                traceback.print_tb(ex.__traceback__, limit=1)
                print('', file=sys.stderr)

        # Coindexation variables (we already checked the sister of Clause_rel)
        idx2constits = defaultdict(set)
        for i,node in self.tokens.items():
            if node.label:
                idx2constits[node.label].add(node)
                if node.constituent not in ('GAP','V_aux') and node.constituent in LEX:
                    # exception: sister to a relative clause
                    siboffset = self.children[node.head].index(i)
                    hasrsister = siboffset<len(self.children[node.head])-1
                    if not hasrsister or not ((rsister := self.tokens[self.children[node.head][siboffset+1]]).constituent=='Clause_rel' and rsister.deprel=='Mod'):
                        eprint(f'Error: Non-gap coindexed constituent must not be a lexical category other than V_aux ({node.constituent}): "{node.text}" in sentence {self.sentid}')
            elif node.constituent=='GAP':
                eprint(f'Error: There is a GAP with no coindexation variable in sentence {self.sentid}')
        for idx,constits in idx2constits.items():
            if len(constits)<2:
                eprint(f'Likely error: Variable {idx} appears only once in sentence {self.sentid}')
            elif len(constits)>=3 and not any(x.deprel=='Postnucleus' for x in constits):
                # Valid with Postnucleus for delayed right constituent coordination: officiate at --x or bless --x [same gender marriages]x
                # check for note indicating other exceptions
                ant = next(node for node in constits if node.constituent!='GAP')
                pnode = self.tokens[ant.head]
                if "multi-gaps-ok" in (pnode.note or ''):
                    pass
                else:
                    eprint(f'Likely error: Variable {idx} appears {len(constits)} times in sentence {self.sentid} (note that if an overt relativizer is coindexed to a GAP, its antecedent is not)')
            if not any(n.constituent=='GAP' for n in constits):
                eprint(f'Error: Variable {idx} does not appear on any GAP in sentence {self.sentid}')

        return nWarn

    def __str__(self):
        return self.draw().strip()

class State(Enum):
    NONE = 0
    NODE = 1
    EDGE = 2
    PROPERTY = 3
    TEXT = 4
    OPEN_PAREN = 5
    CLOSE_PAREN = 6
    TERMINAL = 7
    TEXT_ESCAPE = 8

def parse(s: str) -> List[Tree]:
    """Parse the given string into trees."""
    s = s.replace('\n', ' ')

    tokens = []
    token = ""
    status = State.NODE
    for char in s:
        if char == ':' and status in [State.NODE, State.NONE]:
            token = token.strip()
            if token:
                if token[0] == '(':
                    tokens.append(('(', State.OPEN_PAREN))
                    tokens.append((token[1:], status))
                elif token[0] == '"':
                    tokens.append((token[1:-1], State.TEXT))
                else:
                    tokens.append((token, State.TERMINAL))
            token = ''
            status = State.EDGE
        elif char == ')' and status in [State.NODE, State.NONE]:
            token = token.strip()
            if token:
                if token[0] == '(':
                    tokens.append(('(', State.OPEN_PAREN))
                    tokens.append((token[1:], status))
                elif token[0] == '"':
                    tokens.append((token[1:-1], State.TEXT))
                else:
                    tokens.append((token, State.TERMINAL))
            tokens.append((')', State.CLOSE_PAREN))
            token = ''
            status = State.NODE
        elif char == '(' and status == State.NODE and token.strip():
            raise Exception(f'Open paren not allowed after node "{token.strip()}" (missing edge?)')
        elif char == ' ' and status in [State.EDGE]:
            tokens.append((token.strip(), status))
            token = ''
            token += char
            status = State.NODE
        elif char == '"' and status in [State.EDGE, State.NODE]:
            if token.strip(): tokens.append((token.strip(), status))
            token = ''
            status = State.TEXT
        elif char == '"' and status in [State.TEXT]:
            tokens.append((token.strip(), status))  # Note: may be empty string if input was ""
            token = ''
            status = State.NODE
        elif char == "\\" and status in [State.TEXT]:
            status = State.TEXT_ESCAPE
        elif status in [State.TEXT_ESCAPE]:
            assert char=='"' or char=='\\',f'Unrecognized backslash escape in string: ' + repr("\\"+char)
            token += char
            status = State.TEXT
        elif status in [State.NODE, State.EDGE, State.TEXT, State.TERMINAL]:
            token += char

    res = []
    result = None
    stack = []
    count = 0
    edge = None
    d = 0
    for token, state in tokens:
        # if state in [State.NODE, State.TERMINAL, State.TEXT]: print(state, token, stack)
        # else: print(state, stack)
        if state == State.OPEN_PAREN:
            d += 1
        elif state == State.NODE:
            assert len(stack) == d - 1
            if stack: result.add_token(None, edge, token, count, stack[-1][1])
            else:
                if result: res.append(result)
                result = Tree()
                count = 0
                result.add_token(None, '', token, count, -1)
            stack.append((token, count))
            count += 1
        elif state == State.EDGE:
            edge = token
        elif state == State.TERMINAL:
            result.add_token(None, edge, token, count, stack[-1][1])
            count += 1
        elif state == State.TEXT:
            result.add_token(token, edge, None, count, stack[-1][1])
            count += 1
        elif state == State.CLOSE_PAREN:
            d -= 1
            try:
                stack.pop()
            except IndexError:
                raise Exception('Mismatched brackets')

    if result: res.append(result)
    return res
