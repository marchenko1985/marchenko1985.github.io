# Collect ASP.NET Web Forms control styles in the head and scripts at the end

We had hundreds of user controls. Keeping CSS and JavaScript next to each control made editing easier, but scattered their output across the page. I derived two controls from `PlaceHolder`. `RenderControl` emits nothing at the original position. `OnPreRender` moves the content into a shared destination.

## Page and user control

```aspx
<%@ Page Language="C#" AutoEventWireup="true" CodeBehind="Default.aspx.cs" Inherits="AssetsPlaceHolder._Default" %>

<%@ Register Assembly="Rabota2.Controls" Namespace="Rabota2.Controls" TagPrefix="rua" %>
<%@ Register src="Control1.ascx" tagname="Control1" tagprefix="uc1" %>
<!DOCTYPE HTML>
<html lang="ru">
<head runat="server">
    <title>AssetsPlaceHolder</title>
</head>
<body>
    <form id="form1" runat="server">
        <h3>Assets Place Holder</h3>
        <rua:CssPlaceHolder ID="CssPlaceHolder1" runat="server">
            <style type="text/css">
                body, .<%= Control11.ClientID%> {
                    color:#f00;
                }
            </style>
        </rua:CssPlaceHolder>
        <uc1:Control1 ID="Control11" runat="server" />
    </form>
</body>
</html>
```

```aspx
<%@ Control Language="C#" AutoEventWireup="true" CodeBehind="Control1.ascx.cs" Inherits="AssetsPlaceHolder.Control1" %>
<%@ Register Assembly="Rabota2.Controls" Namespace="Rabota2.Controls" TagPrefix="rua" %>

<p>Hello From Control 1</p>
<rua:JavaScriptPlaceHolder ID="JavaScriptPlaceHolder1" runat="server">
<script>
    alert('hello <%= this.ClientID%>');
</script>
</rua:JavaScriptPlaceHolder>
```

## Rendered page

```html
<!DOCTYPE html>

<html lang="ru">
  <head>
    <title>AssetsPlaceHolder</title>
    <style id="rua-css-js">
      body,
      .Control11 {
        color: #f00;
      }
    </style>
    <script id="rua-head-js"></script>
  </head>

  <body>
    <form name="form1" method="post" action="" id="form1">
      <div>
        <input
          type="hidden"
          name="__VIEWSTATE"
          id="__VIEWSTATE"
          value="/wEPDwULLTIwMDgxNjI2MDEPZBYEAgEPZBYCAgEPFgIeCWlubmVyaHRtbAV+DQogICAgICAgICAgICANCiAgICAgICAgICAgICAgICBib2R5LCAuQ29udHJvbDExIHsNCiAgICAgICAgICAgICAgICAgICAgY29sb3I6I2YwMDsNCiAgICAgICAgICAgICAgICB9DQogICAgICAgICAgICANCiAgICAgICAgZAIDD2QWAgIFDxYCHwAFJQ0KDQogICAgYWxlcnQoJ2hlbGxvIENvbnRyb2wxMScpOw0KDQpkZOBnZ28jerbTEhM0uBSmjX6KuQCa6Co5bwXXdVV5yALk"
        />
      </div>

      <h3>Assets Place Holder</h3>

      <p>Hello From Control 1</p>

      <script id="rua-closure-js">
        alert('hello Control11')
      </script>
    </form>
  </body>
</html>
```

![Placeholders in the Visual Studio designer](assetsplaceholder.png)

The [implementation and designer](AssetsPlaceHolder.cs) show how each subclass selects its destination. Check dependency order when moving scripts. The original TODOs were a configuration switch, minification and file references. Moving the markup alone did none of those.
