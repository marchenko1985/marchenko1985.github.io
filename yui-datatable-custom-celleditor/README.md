# Edit two fields in one YUI DataTable cell

I needed a variable number of language and proficiency pairs in a form. Each pair should look like one cell, but saving it must update both fields in the underlying row. A standard text editor changed only the language ID.

## Display the pair

In YUI 2.8.0r4 I used the unminified DataTable source to follow the editor lifecycle. `lng` holds the records. `languages` and `skills` translate their numeric IDs into labels. The formatter reads both values from `oRecord` because `oData` only contains the language.

```html
<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">
<html xmlns="http://www.w3.org/1999/xhtml">
  <head>
    <meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
    <link rel="stylesheet" type="text/css" href="http://yui.yahooapis.com/2.8.0r4/build/fonts/fonts-min.css" />
    <link rel="stylesheet" type="text/css" href="http://yui.yahooapis.com/2.8.0r4/build/datatable/assets/skins/sam/datatable.css" />
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/yahoo-dom-event/yahoo-dom-event.js"></script>
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/element/element.js"></script>
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/datasource/datasource.js"></script>
    <script type="text/javascript" src="http://yui.yahooapis.com/2.8.0r4/build/datatable/datatable.js"></script>
  </head>
  <body class="yui-skin-sam">
    <div id="languagesDiv"></div>
    <script type="text/javascript">
      YAHOO.namespace('example')

      YAHOO.example.Data = {
        languages: [
          { label: 'english', value: 1 },
          { label: 'russian', value: 2 },
          { label: 'ukrainian', value: 3 }
        ],

        skills: [
          { label: 'little', value: 1 },
          { label: 'middle', value: 2 },
          { label: 'good', value: 3 }
        ],

        lng: [
          { language: 2, skill: 3 },
          { language: 3, skill: 3 }
        ]
      }

      YAHOO.example.getLabel = function (opts, val) {
        for (var i = 0; i < opts.length; i++) {
          if (opts[i].value == val) {
            return opts[i].label
          }
        }
        return '- N/A -'
      }

      var formatLanguage = function (elCell, oRecord, oColumn, oData) {
        var langname = YAHOO.example.getLabel(YAHOO.example.Data.languages, oRecord.getData('language'))
        var langskill = YAHOO.example.getLabel(YAHOO.example.Data.skills, oRecord.getData('skill'))

        elCell.innerHTML = langname + ' (' + langskill + ')'
      }

      var myColumnDefs = [{ formatter: formatLanguage, label: 'LANGUAGES', key: 'language' }]

      var myDataSource = new YAHOO.util.DataSource(YAHOO.example.Data.lng)
      myDataSource.responseType = YAHOO.util.DataSource.TYPE_JSARRAY
      myDataSource.responseSchema = { fields: ['language', 'skill'] }

      var myDataTable = new YAHOO.widget.DataTable('languagesDiv', myColumnDefs, myDataSource, {})
    </script>
  </body>
</html>
```

![Language and skill rendered together](yui-datatable-custom-celleditor-step1.png)

## Change the unit of editing

I copied `TextboxCellEditor`, renamed it `LanguageCellEditor` and kept its `BaseCellEditor` inheritance. That gave me a working editor, but typing a number still changed only the language.

![First editor accepting a numeric language ID](yui-datatable-custom-celleditor-step2.png)

The decisive changes were in `attach` and `save`. After the base attach succeeds, keep the whole record as `this.value`. Use it to reset both dropdowns. On save, `getInputValue` returns a pair and `updateRow` applies it together. The implementation uses private YUI fields, so it depends on the version.



```js
;(function () {
  YAHOO.widget.LanguageCellEditor = function (oConfigs) {
    this._sId = 'yui-languageceditor' + YAHOO.widget.BaseCellEditor._nCount++
    YAHOO.widget.LanguageCellEditor.superclass.constructor.call(this, 'language', oConfigs)
  }

  YAHOO.lang.extend(YAHOO.widget.LanguageCellEditor, YAHOO.widget.BaseCellEditor, {
    // CELL EDITOR OVERRIDEN METHOD, TO EDIT ENTIRE ROW
    // RATHER THAT CELL
    // START: DO NOT CHANGE THIS
    attach: function (oDataTable, elCell) {
      if (YAHOO.widget.LanguageCellEditor.superclass.attach.call(this, oDataTable, elCell) == false) return false
      // CHANGE: rewrite current value with entire record
      this.value = this._oRecord
      return true
    },

    save: function () {
      // Get new value
      var inputValue = this.getInputValue()
      var validValue = inputValue

      // Validate new value
      if (this.validator) {
        validValue = this.validator.call(this.getDataTable(), inputValue, this.value, this)
        if (validValue === undefined) {
          if (this.resetInvalidData) {
            this.resetForm()
          }
          this.fireEvent('invalidDataEvent', {
            editor: this,
            oldData: this.value,
            newData: inputValue
          })
          YAHOO.log('Could not save Cell Editor input due to invalid data ' + YAHOO.lang.dump(inputValue), 'warn', this.toString())
          return
        }
      }

      var oSelf = this
      var finishSave = function (bSuccess, oNewValue) {
        var oOrigValue = oSelf.value
        if (bSuccess) {
          // Update new value
          oSelf.value = oNewValue

          // CHANGED: we update entire row rather that
          // single cell
          // oSelf.getDataTable().updateCell(oSelf.getRecord(),
          // oSelf.getColumn(), oNewValue);
          oSelf.getDataTable().updateRow(oSelf.getRecord(), oNewValue)

          // Hide CellEditor
          oSelf.getContainerEl().style.display = 'none'
          oSelf.isActive = false
          oSelf.getDataTable()._oCellEditor = null

          oSelf.fireEvent('saveEvent', {
            editor: oSelf,
            oldData: oOrigValue,
            newData: oSelf.value
          })
          YAHOO.log('Cell Editor input saved', 'info', this.toString())
        } else {
          oSelf.resetForm()
          oSelf.fireEvent('revertEvent', {
            editor: oSelf,
            oldData: oOrigValue,
            newData: oNewValue
          })
          YAHOO.log('Could not save Cell Editor input ' + YAHOO.lang.dump(oNewValue), 'warn', oSelf.toString())
        }
        oSelf.unblock()
      }

      this.block()
      if (YAHOO.lang.isFunction(this.asyncSubmitter)) {
        this.asyncSubmitter.call(this, finishSave, validValue)
      } else {
        finishSave(true, validValue)
      }
    },
    // END: DO NOT CHANGE THIS

    // CELL EDITOR PROPERTIES
    ddlLanguageName: null,
    ddlLanguageSkill: null,
    languageOptions: null,
    languageSkillOptions: null,

    // CELL EDITOR IMPLEMENTED METHODS
    renderForm: function () {
      var elLanguageName = this.getContainerEl().appendChild(document.createElement('select'))
      elLanguageName.style.zoom = 1
      this.ddlLanguageName = elLanguageName

      var elNAOption = document.createElement('option')
      elNAOption.value = 0
      elNAOption.innerHTML = '- N/A -'
      elLanguageName.appendChild(elNAOption)

      if (YAHOO.lang.isArray(this.languageOptions)) {
        var dropdownOption, elOption
        for (var i = 0, j = this.languageOptions.length; i < j; i++) {
          dropdownOption = this.languageOptions[i]
          elOption = document.createElement('option')
          elOption.value = YAHOO.lang.isValue(dropdownOption.value) ? dropdownOption.value : dropdownOption
          elOption.innerHTML = YAHOO.lang.isValue(dropdownOption.label) ? dropdownOption.label : dropdownOption
          elOption = elLanguageName.appendChild(elOption)
        }
      }

      var elLanguageSkill = this.getContainerEl().appendChild(document.createElement('select'))
      elLanguageSkill.style.zoom = 1
      this.ddlLanguageSkill = elLanguageSkill

      var elNAOption = document.createElement('option')
      elNAOption.value = 0
      elNAOption.innerHTML = '- N/A -'
      elLanguageSkill.appendChild(elNAOption)

      if (YAHOO.lang.isArray(this.languageSkillOptions)) {
        var dropdownOption, elOption
        for (var i = 0, j = this.languageSkillOptions.length; i < j; i++) {
          dropdownOption = this.languageSkillOptions[i]
          elOption = document.createElement('option')
          elOption.value = YAHOO.lang.isValue(dropdownOption.value) ? dropdownOption.value : dropdownOption
          elOption.innerHTML = YAHOO.lang.isValue(dropdownOption.label) ? dropdownOption.label : dropdownOption
          elOption = elLanguageSkill.appendChild(elOption)
        }
      }

      if (this.disableBtns) {
        this.handleDisabledBtns()
      }
    },

    resetForm: function () {
      this.ddlLanguageName.value = YAHOO.lang.isValue(this.value.getData('language')) ? this.value.getData('language') : 0
      this.ddlLanguageSkill.value = YAHOO.lang.isValue(this.value.getData('skill')) ? this.value.getData('skill') : 0
    },

    getInputValue: function () {
      var res = {}
      res.language = this.ddlLanguageName.value
      res.skill = this.ddlLanguageSkill.value
      return res
    }
  })

  YAHOO.lang.augmentObject(YAHOO.widget.LanguageCellEditor, YAHOO.widget.BaseCellEditor)
})()
```



![Language and proficiency dropdowns](yui-datatable-custom-celleditor-step3.png)

## Add and delete rows

Replace the original formatter and column definitions before constructing the table. The delete link passes the record ID, which remains useful if the row order changes. Stop the click so the same action doesn’t also open the editor.

```js
var formatLanguage = function (elCell, oRecord, oColumn, oData) {
  var langname = YAHOO.example.getLabel(YAHOO.example.Data.languages, oRecord.getData('language'))
  var langskill = YAHOO.example.getLabel(YAHOO.example.Data.skills, oRecord.getData('skill'))

  elCell.innerHTML =
    '<a href="javascript:void(0)" onclick="deleteLanguage(event, \'' +
    oRecord.getId() +
    '\')" style="text-decoration:none;color:#f00;">x</a> ' +
    langname +
    ' (' +
    langskill +
    ')'
}

var myColumnDefs = [
  {
    label: 'LANGUAGES <button type="button" onclick="addLanguage(event)">add</button>',
    key: 'language',
    formatter: formatLanguage,
    editor: new YAHOO.widget.LanguageCellEditor({
      languageOptions: YAHOO.example.Data.languages,
      languageSkillOptions: YAHOO.example.Data.skills
    })
  }
]
```



```js
function addLanguage(e) {
  // PREVENT BLUR EVENTS
  e = e || window.event
  YAHOO.util.Event.stopEvent(e)

  var r = {}
  r.language = 0
  r.skill = 0

  myDataTable.addRow(r)
  myDataTable.showCellEditor(myDataTable.getLastTrEl().cells[0])
}

function deleteLanguage(e, recordId) {
  // PREVENT SHOW CELL EDITOR EVENT
  e = e || window.event
  YAHOO.util.Event.stopEvent(e)

  myDataTable.deleteRow(recordId)
}
```

Wire the cell click after creating the table with these column definitions.

```js
myDataTable.subscribe('cellClickEvent', myDataTable.onEventShowCellEditor)
```

![Add button in the header and delete links on the rows](yui-datatable-custom-celleditor-step4.png)

## Make the floating editor look inline

I matched the cell height to the editor while it was visible and reset it on cancel or successful save. These are method fragments for the same editor. The 14-pixel width adjustment was specific to the skin.

```js
fixTdHeight: function(bSetHeightToAuto){
    this.getTdEl().style.height = (bSetHeightToAuto) ? 'auto' : this.getContainerEl().offsetHeight + 'px';
}
```



```js
move: function(){
    this.getContainerEl().style.width = (this.getTdEl().offsetWidth - 14) + "px";
    YAHOO.widget.LanguageCellEditor.superclass.move.call(this);
},

show: function(){
    YAHOO.widget.LanguageCellEditor.superclass.show.call(this);
    this.fixTdHeight(false);
},

cancel: function(){
    YAHOO.widget.LanguageCellEditor.superclass.cancel.call(this);
    this.fixTdHeight(true);
},
```

Call `oSelf.fixTdHeight(true)` in the successful save branch before hiding the editor.

![Expanded row matching the editor height](yui-datatable-custom-celleditor-step5.png)

## Distinguish a draft from an existing row

A new row starts with two zero values. Cancel should remove that draft while keeping an existing row. When validation fails, I wanted to leave the editor open and show an error so the user could correct it. The snippets above cover the editor and layout. The final draft tracking and error display survive only in the screenshots and recording.

![Final language editor with validation](yui-datatable-custom-celleditor-result.png)

[Watch the original control in use](https://www.youtube.com/watch?v=hMQz_MLIxQw)
