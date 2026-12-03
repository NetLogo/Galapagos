import keywords from "/keywords.js"
import CodeUtils from "/beak/widgets/code-utils.js"
import { RactiveCodeContainerMultiline } from "./subcomponent/code-container.js"
import RactiveSearchableSelect from "./subcomponent/searchable-select.js"

RactiveCodePane = Ractive.extend({
  components: {
    codeContainer:    RactiveCodeContainerMultiline
    searchableSelect: RactiveSearchableSelect
  }

  data: -> {
    # Props
    isReadOnly:        undefined # Boolean
    code:              ""        # String
    lastCompiledCode:  undefined # String
    lastCompileFailed: undefined # Boolean
    jumpToCode:        undefined # { start: Int, end: Int }
    jumpToProcedure:   undefined # String
    compilerErrors:    []        # Array[CompilerError | String]
    runtimeErrors:     []        # Array[{ message: String, start: Int, end: Int }]

    # Internal State
    procedureNames:          {} # Object<String, Number>
    procedureNamesAsOptions: [] # Array[{value: String, label: String}]
    selectedProcedure:       null # String | null
    lastAttemptedCode:       undefined # String
    autoCompleteStatus:      false # Boolean
  }

  computed: {
    # Boolean
    isStale: "(code !== lastCompiledCode) || lastCompileFailed"
  }

  observe: {
    code: {
      handler: (code) ->
        @findComponent('codeContainer').setCode(code)
      init: false
    }
    lastCompiledCode: {
      handler: -> @_computeProcedureOptions()
      init: false
    }
    jumpToCode: ->
      @_jumpToCode()
    jumpToProcedure: ->
      @_jumpToProcedure()
    compilerErrors: ->
      @_markErrors()
    runtimeErrors: ->
      @_markErrors()
  }

  on: {
    complete: ->
      @_setupCtrlS()
      CodeMirror.registerHelper('hint', 'fromList', @_netlogoHintHelper)
      @_registerHintWords()
      @_setupAutoComplete()
      @_jumpToCode()
      @_jumpToProcedure()
      @_computeProcedureOptions()
      @_markErrors()
      return

    # (Context, "user" | "system" | "blur") => Unit
    recompile: (_, source) ->
      @set('lastAttemptedCode', @get('code'))
      @clearErrors()
      @_registerHintWords()
      if source isnt 'blur'
        @findComponent('codeContainer').focus()
      return

    # (Context) => Unit
    'tab-blur': (context) ->
      target   = context.event.relatedTarget
      leftTab  = target? and not context.node.contains(target)
      code     = @get('code')
      hasEdits = (code isnt @get('lastCompiledCode')) and (code isnt @get('lastAttemptedCode'))
      if leftTab and hasEdits and not @get('isReadOnly')
        @fire('recompile', 'blur')
      return

    'code-changed': (_, code) ->
      @clearErrors()
      @set('code', code)
      return

    'searchableSelect.open': ->
      @_computeProcedureOptions()
      return

    'searchableSelect.change': (_, value) ->
      procedureNames = @get('procedureNames')
      index = procedureNames[value]
      @findComponent('codeContainer').highlightProcedure(value, index)
      return
  }

  # () => Unit
  _computeProcedureOptions: ->
    names = CodeUtils.findProcedureNames(@get('code'), 'as-written')
    opts  = Object.keys(names).sort().map((n) -> { value: n, label: n })
    @set({ procedureNames: names, procedureNamesAsOptions: opts })
    return

  # () => Unit
  focus: ->
    @findComponent('codeContainer').focus()
    return

  # () => Unit
  refresh: ->
    @findComponent('codeContainer').refresh()
    return

  # () => Unit
  clearErrors: ->
    if @get('compilerErrors').length > 0 or @get('runtimeErrors').length > 0
      @set({ compilerErrors: [], runtimeErrors: [] })
    return

  # () => Unit
  _markErrors: ->
    toMarker = (className) -> (error) ->
      { start: error.start, end: error.end, message: error.message, className }
    markers =
      @get('compilerErrors').map(toMarker('netlogo-code-error-marker'))
        .concat(@get('runtimeErrors').map(toMarker('netlogo-code-runtime-error-marker')))
    @findComponent('codeContainer')?.set('errorMarkers', markers)
    return

  # () => Unit
  _jumpToCode: ->
    location = @get('jumpToCode')
    if location?
      @set('jumpToCode', null)
      @findComponent('codeContainer').set('jumpToCode', location)
    return

  # () => Unit
  _jumpToProcedure: ->
    procName = @get('jumpToProcedure')
    if procName?
      @set('jumpToProcedure', null)
      procedureNames = CodeUtils.findProcedureNames(@get('code'), 'upper')
      index          = procedureNames[procName.toUpperCase()]
      if index?
        @findComponent('codeContainer').set('jumpToProcedure', { procName, index })
    return

  _setupCtrlS: ->
    editor = @findComponent('codeContainer').getEditor()
    if editor?
      editor.addKeyMap({
        'Ctrl-S': =>
          if @get('isStale')
            @fire('recompile', 'user')
          @findComponent('codeContainer').focus()
      })
    return

  _netlogoHintHelper: (cm, options) ->
    cur   = cm.getCursor()
    token = cm.getTokenAt(cur)
    to    = CodeMirror.Pos(cur.line, token.end)
    if token.string and /\S/.test(token.string[token.string.length - 1])
      term = token.string
      from = CodeMirror.Pos(cur.line, token.start)
    else
      term = ''
      from = to
    found = options.words.filter((word) -> word.slice(0, term.length) is term)
    if found.length > 0
      return { list: found, from: from, to: to }

  _autoCompleteWords: ->
    allKeywords       = new Set(keywords.all)
    supportedKeywords = Array.from(allKeywords)
      .filter((kw) -> not keywords.unsupported.includes(kw))
      .map(   (kw) -> kw.replace("\\", ""))
    Object.keys(CodeUtils.findProcedureNames(@get('code'), 'lower')).concat(supportedKeywords)

  _registerHintWords: ->
    CodeMirror.registerHelper('hintWords', 'netlogo', @_autoCompleteWords())
    return

  _setupAutoComplete: ->
    editor = @findComponent('codeContainer').getEditor()
    if editor?
      editor.on('keyup', (cm, event) =>
        if not cm.state.completionActive and event.keyCode > 64 and event.keyCode < 91 and @get('autoCompleteStatus')
          cm.showHint({completeSingle: false})
      )
    return

  template: """
    <div id="netlogo-code-tab" class="netlogo-tab-content netlogo-code-container"
         on-focusout="tab-blur">
      <ul class="netlogo-codetab-widget-list">
        <li class="netlogo-codetab-widget-listitem">
          <div class="netlogo-procedurenames-dropdown">
            <searchableSelect
              options="{{procedureNamesAsOptions}}"
              selected="{{selectedProcedure}}"
              placeholder="Jump to Procedure" />
          </div>
        </li>
        <li class="netlogo-codetab-widget-listitem">
          {{# !isReadOnly }}
            <button
              class="netlogo-widget nlw-ui-button netlogo-recompilation-button"
              {{# !isStale}}disabled{{/}}
              on-click="['recompile', 'user']"
            >Recompile Code</button>
          {{/}}
        </li>
        <li class="netlogo-codetab-widget-listitem">
          <input type='checkbox' class="netlogo-autocomplete-checkbox" checked='{{autoCompleteStatus}}'>
          <label class="netlogo-autocomplete-label">
            Auto Complete {{# autoCompleteStatus}}Enabled{{else}}Disabled{{/}}
          </label>
        </li>
      </ul>
      <codeContainer id="netlogo-code-tab-editor"
                     initialCode={{code}}
                     injectedConfig="{ lineNumbers: true, readOnly: {{isReadOnly}} }"
                     extraClasses="['netlogo-code-tab']" />
    </div>
  """
})

export default RactiveCodePane
